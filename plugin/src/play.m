// The sound thread. The engine makes rows of 16 frames at 48 kHz. What a key, a knob or the host's song does counts from the next row on, counted from the
// start and not from the slice; so the size of the host's slices changes no sample, and a bounce is what was played.
#import "plug.h"
#include <Accelerate/Accelerate.h>

#define FADE 16          // rows, 5 ms: what a sound needs to go without a click
#define BEATS 4096       // the engine's song goes round after so many
#define ASTRAY 240       // frames, 5 ms: only when the host's song is further away than that, it jumps

static double bessel(double x) { double s = 1, t = 1; for (int k = 1; k < 40; k++) { t *= x / (2 * k) * x / (2 * k); s += t; } return s; }
void play_begin(Plug *p) {
  // Other rates than 48 kHz: 64 points of a windowed sine (Kaiser, about 90 dB), 512 places between two frames and a line between those.
  double c = fmin(1, p->rate / 48000) * (p->rate == 44100 ? .985 : .96), beta = 8.9;
  for (int q = 0; q <= PHASES; q++) {
    double w[TAPS], sum = 0;
    for (int t = 0; t < TAPS; t++) { double x = t - (TAPS / 2 - 1) - q / (double)PHASES, u = x / (TAPS / 2); w[t] = fabs(u) >= 1 ? 0 : (x ? sin(M_PI * c * x) / (M_PI * x) : c) * bessel(beta * sqrt(1 - u * u)) / bessel(beta); sum += w[t]; }
    for (int t = 0; t < TAPS; t++) p->sinc[q][t] = w[t] / sum;
  }
  p->delay = p->rate == 48000 ? 0 : (int)ceil(TAPS / 2 * p->rate / 48000);
  play_reset(p);
}
// As if just opened: nothing sounds, no key is down.
void play_reset(Plug *p) {
  os_unfair_lock_lock(&p->notes); p->ins = 0; p->lost = false; os_unfair_lock_unlock(&p->notes);
  if (p->next) { if (p->now) p->gone[p->many_gone++] = p->now; p->now = p->next; p->next = NULL; }
  if (p->now) { E.hush(p->now->engine); E.bend(p->now->engine, 0); }
  p->waits = 0; p->outs = p->made = 0; p->have = p->rate == 48000 ? 0 : 2 * TAPS; p->base = -p->have; memset(p->el, 0, 2 * TAPS * 4); memset(p->er, 0, 2 * TAPS * 4);
  memset(p->held, 0, sizeof p->held); p->pedal = false; p->bend = 0; p->fade = 0; p->hushes = false; p->hold = 1; p->tempo_at = -48000;
  p->runs = false; if (p->now) E.stand(p->now->engine, true);
}
void play_queue(Plug *p, Event e) {
  os_unfair_lock_lock(&p->notes);
  if (p->ins < EVENTS) p->in[p->ins++] = e; else p->lost = true; // more than fits into one slice: all keys come up, none hangs
  os_unfair_lock_unlock(&p->notes);
}
static void act(Plug *p, Event e) {
  uint64_t h = p->now->engine;
  switch (e.what) {
    case DOWN: p->held[e.key] = e.value; E.press(h, e.key, e.value); break;
    case UP: p->held[e.key] = 0; E.release(h, e.key); break;
    case PEDAL: p->pedal = e.value > 0; E.pedal(h, p->pedal); break;
    case BEND: p->bend = e.value; E.bend(h, e.value); break;
    case OFF: memset(p->held, 0, sizeof p->held); p->pedal = false; E.let_go(h); break;
    case SILENCE: memset(p->held, 0, sizeof p->held); p->pedal = false; p->hushes = true; break;
    case TURN: { Knob *k = sound_knob(p->now, e.param); if (k) E.turn(h, k->index, fmaxf(k->low, fminf(k->high, e.value))); break; }
  }
}
static void at_tempo(Plug *p, double bpm) {
  if (bpm == p->bpm && p->now->bpm == bpm) return;
  if (E.tempo(p->now->engine, bpm)) { p->place *= p->bpm / bpm; p->bpm = p->now->bpm = bpm; }
}
static void to_place(Plug *p) {
  uint64_t h = p->now->engine; double all = BEATS * 60 / p->bpm * 48000; p->place = fmod(p->place, all); if (p->place < 0) p->place += all;
  E.stand(h, false); E.seek(h, (uint64_t)llround(p->place)); p->place = round(p->place);
}
// The old sound is gone: the new one takes over the keys that are still down.
static void comes(Plug *p) {
  p->gone[p->many_gone++] = p->now; p->now = p->next; p->next = NULL; atomic_fetch_add(&p->swaps, 1);
  uint64_t h = p->now->engine; double bpm = p->bpm; if (p->now->bpm != bpm && E.tempo(h, bpm)) p->now->bpm = bpm;
  if (p->runs) to_place(p); else E.stand(h, true);
  E.bend(h, p->bend); E.pedal(h, p->pedal);
  for (int k = 0; k < KEYS; k++) if (p->held[k] > 0) E.press(h, k, p->held[k]);
}
static void mend(void *v) { Plug *p = v; os_unfair_lock_lock(&p->table); NSDictionary *o = sound_kept(p->shown); os_unfair_lock_unlock(&p->table); if (!atomic_load(&p->closed)) plug_take(p, o, NULL); plug_drop(p); }
static void row(Plug *p, float *l, float *r) {
  if ((p->next || p->hushes) && !p->fade && p->many_gone < 63) p->fade = FADE;
  for (int k = 0; k < p->now->knobs; k++) { Knob *q = &p->now->knob[k]; if (atomic_load_explicit(&q->turned, memory_order_relaxed) && atomic_exchange(&q->turned, false)) E.turn(p->now->engine, q->index, atomic_load(&q->value)); }
  int n = 0; while (n < p->waits && p->wait[n].at <= p->made) act(p, p->wait[n++]);
  if (n) { memmove(p->wait, p->wait + n, (p->waits - n) * sizeof *p->wait); p->waits -= n; }
  if (!E.play(p->now->engine, l, ROW, r, ROW)) {
    // The engine stopped in the middle of something. The sound is opened anew, off this thread.
    memset(l, 0, ROW * 4); memset(r, 0, ROW * 4);
    if (!p->broken) { p->broken = true; dispatch_async_f(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), plug_hold(p), mend); }
  } else p->broken = false;
  if (p->fade) {
    for (int i = 0; i < ROW; i++) { float g = (p->fade - (i + 1.f) / ROW) / FADE; l[i] *= g; r[i] *= g; }
    if (!--p->fade) { if (p->hushes) { p->hushes = false; E.hush(p->now->engine); } if (p->next) comes(p); }
  }
  p->made += ROW; if (p->runs) p->place += ROW;
}
// Where the host's song is, and how fast.
static void follow(Plug *p, double step) {
  Float64 beat = 0, bpm = 0; Boolean plays = false, x = false; void *u = p->host.hostUserData;
  if (!p->host.beatAndTempoProc || p->host.beatAndTempoProc(u, &beat, &bpm) || !isfinite(beat)) { if (p->runs) { p->runs = false; E.stand(p->now->engine, true); } return; }
  bool said = p->host.transportStateProc2 && !p->host.transportStateProc2(u, &plays, NULL, &x, NULL, NULL, NULL, NULL);
  if (!said) said = p->host.transportStateProc && !p->host.transportStateProc(u, &plays, &x, NULL, NULL, NULL, NULL);
  if (!said) plays = false;
  // A tempo that glides is followed fifty times a second. A changed one costs half a millisecond.
  if (isfinite(bpm) && bpm >= 20 && bpm <= 400 && (bpm != p->bpm || bpm != p->now->bpm) && p->made - p->tempo_at >= 960) { at_tempo(p, bpm); p->tempo_at = p->made; }
  if (!plays) { if (p->runs) { p->runs = false; E.stand(p->now->engine, true); } return; }
  double all = BEATS * 60 / p->bpm * 48000, is = fmod(beat * 60 / p->bpm * 48000 + (p->made - p->outs * step), all); if (is < 0) is += all;
  if (!p->runs || fabs(is - p->place) > ASTRAY) { p->runs = true; p->place = is; to_place(p); }
}
void play_slice(Plug *p, UInt32 n) {
  uint64_t old = __builtin_arm_rsr64("fpcr"); __builtin_arm_wsr64("fpcr", 0); // the smallest numbers count here as they do in the command line
  bool same = p->rate == 48000; double step = 48000 / p->rate; int64_t whole = (int64_t)p->rate; bool exact = whole == p->rate;
  os_unfair_lock_lock(&p->notes);
  if (p->lost) { p->ins = 0; p->waits = 0; p->in[p->ins++] = (Event){0, OFF}; p->lost = false; }
  for (int i = 0; i < p->ins && p->waits < EVENTS; i++) { Event e = p->in[i]; e.at = (p->outs + e.at) * step; int j = p->waits++; while (j > 0 && p->wait[j - 1].at > e.at) { p->wait[j] = p->wait[j - 1]; j--; } p->wait[j] = e; }
  p->ins = 0; os_unfair_lock_unlock(&p->notes);
  int64_t last = p->outs + n - 1, need = (same ? last : exact ? last * 48000 / whole : (int64_t)floor(last * step)) + 1;
  if (p->made < need) follow(p, step);
  while (p->made < need) { row(p, p->el + p->have, p->er + p->have); p->have += ROW; }
  int64_t used;
  if (same) { memcpy(p->l, p->el + (p->outs - p->base), n * 4); memcpy(p->r, p->er + (p->outs - p->base), n * 4); used = p->outs + n; }
  else {
    int64_t a = 0;
    for (UInt32 i = 0; i < n; i++) {
      int64_t j = p->outs + i - p->delay; double f;
      if (exact) { int64_t x = j * 48000; a = x / whole; if (x % whole < 0) a--; f = (double)(x - a * whole) / whole; } else { double x = j * step; a = (int64_t)floor(x); f = x - a; }
      double g = f * PHASES; int q = (int)g; float w[TAPS], t = g - q; const float *in = p->el + (a - TAPS / 2 + 1 - p->base), *im = p->er + (a - TAPS / 2 + 1 - p->base);
      vDSP_vintb(p->sinc[q], 1, p->sinc[q + 1], 1, &t, w, 1, TAPS); vDSP_dotpr(in, 1, w, 1, &p->l[i], TAPS); vDSP_dotpr(im, 1, w, 1, &p->r[i], TAPS);
    }
    used = a - TAPS / 2 + 1;
  }
  int64_t cut = used - p->base; if (cut > 0) { p->have -= cut; p->base += cut; memmove(p->el, p->el + cut, p->have * 4); memmove(p->er, p->er + cut, p->have * 4); }
  p->outs += n;
  // The guard at the end, as Studio has it: down at once, back in a tenth of a second. Below the top it changes nothing.
  float hold = p->hold, back = 1 - expf(-1 / (.1f * (float)p->rate)); unsigned at = atomic_load_explicit(&p->ear_at, memory_order_relaxed);
  for (UInt32 i = 0; i < n; i++) {
    float x = p->l[i], y = p->r[i]; if (!(fabsf(x) < 100)) x = 0; if (!(fabsf(y) < 100)) y = 0;
    float t = fmaxf(fabsf(x), fabsf(y)); hold += back * (1 - hold); if (hold > .999999f) hold = 1; if (t * hold > TOP) hold = TOP / t;
    p->l[i] = x * hold; p->r[i] = y * hold; atomic_store_explicit(&p->ear[at++ % EAR], (p->l[i] + p->r[i]) / 2, memory_order_relaxed);
  }
  p->hold = hold; atomic_store_explicit(&p->ear_at, at, memory_order_release); atomic_store(&p->rendered, clock_gettime_nsec_np(CLOCK_UPTIME_RAW));
  __builtin_arm_wsr64("fpcr", old);
}
