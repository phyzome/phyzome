#include "live.h"
#include <mach/mach_time.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>

#define GET(p) atomic_load_explicit(p, memory_order_acquire)
#define PUT(p, v) atomic_store_explicit(p, v, memory_order_release)

// ---- From one rate to another: a sinc under a Kaiser window, between 512 places a straight line.
static double bessel(double x) { double s = 1, t = 1; for (int k = 1; k < 40; k++) { t *= x / (2 * k) * x / (2 * k); s += t; } return s; }
static Taps taps_new(double from, double to) {
    Taps t;
    t.scale = to < from ? to / from : 1.0;
    t.half = (int)ceil(HALF / t.scale);
    if (t.half > 96) t.half = 96;
    t.w = calloc((size_t)(PHASES + 1) * 2 * t.half, sizeof(float));
    double cut = 0.92 * t.scale, beta = 6.5;
    for (int p = 0; p <= PHASES; p++) {
        double sum = 0, row[192];
        for (int k = 0; k < 2 * t.half; k++) {
            double x = k - (t.half - 1) - (double)p / PHASES, u = x / t.half;
            double w = fabs(u) >= 1 ? 0 : bessel(beta * sqrt(1 - u * u)) / bessel(beta);
            row[k] = w * (x == 0 ? 1 : sin(M_PI * cut * x) / (M_PI * cut * x)) * cut;
            sum += row[k];
        }
        for (int k = 0; k < 2 * t.half; k++) t.w[(size_t)p * 2 * t.half + k] = (float)(row[k] / sum);
    }
    return t;
}
static float between(const Taps *t, const float *ring, uint64_t mask, double pos) {
    int64_t i = (int64_t)floor(pos);
    double f = (pos - i) * PHASES;
    int p = (int)f;
    float g = (float)(f - p), s = 0;
    const float *a = t->w + (size_t)p * 2 * t->half, *b = a + 2 * t->half;
    for (int k = 0; k < 2 * t->half; k++) s += ring[(uint64_t)(i - t->half + 1 + k) & mask] * (a[k] + g * (b[k] - a[k]));
    return s;
}

// So many 48 kHz frames, and from them so many frames of the input, are needed for the first `out` frames.
static int64_t need_48(const Live *v, double pos) { return v->down.w ? (int64_t)floor(pos) + v->down.half + 1 : (int64_t)pos + 1; }
static int64_t need_in(const Live *v, double pos) { return v->up.w ? (int64_t)floor(pos) + v->up.half + 1 : (int64_t)pos + 1; }

Live *live_new(double rate_in, double rate_out, uint32_t block, int loose) {
    if (!(rate_in >= 32000 && rate_in <= 192000 && rate_out >= 32000 && rate_out <= 192000) || block < 8 || block > (loose ? 8192 : 2048)) return NULL;    // two cards: `block` is the longer of both, at the rate of this one
    Live *v = calloc(1, sizeof(Live));
    if (!v) return NULL;
    v->rec = calloc(REC, sizeof(float));
    v->rate_in = rate_in; v->rate_out = rate_out; v->block = block; v->loose = loose;
    v->step_up = rate_in / 48000; v->step_down = 48000 / rate_out;
    if (loose || rate_in != 48000) v->up = taps_new(rate_in, 48000);
    if (rate_out != 48000) v->down = taps_new(48000, rate_out);
    // The least that has to lie in front: tried for ten seconds of blocks.
    double most = 0;
    for (uint64_t k = 1; k * block < 10 * rate_out; k++) {
        int64_t cells = (need_48(v, (double)(k * block - 1) * v->step_down) + CELL - 1) / CELL * CELL;
        double lacks = (double)need_in(v, (double)(cells - 1) * v->step_up) - floor((double)(k * block) * rate_in / rate_out);
        if (lacks > most) most = lacks;
    }
    v->slack = (int)most;
    // Two clocks: a block of the other card may come late by its whole length.
    if (loose) v->slack += (int)(1.5 * block * (rate_in > rate_out ? rate_in / rate_out : 1)) + 32;
    v->came = (uint64_t)v->slack;
    v->level = -1;
    atomic_init(&v->amount, 1); atomic_init(&v->voice, (float)pow(10, LISTEN_FIRST / 20)); atomic_init(&v->beat, 0.5f); atomic_init(&v->take, 1); atomic_init(&v->least, 1);
    atomic_init(&v->hears, WAY_HERE); v->test_at = v->test_song = 1; v->row_at = -1; v->in_first = (uint64_t)v->slack; v->tells_song = NAN; atomic_init(&v->told_song, NAN);
    v->amount_at = 1; v->rise = v->old_rise = 1; v->voice_at = 0; v->voice_hold = v->take_hold = v->both_hold = 1; v->mute_pause = 120; v->beat_at = 0.5f; v->take_at = 1; v->hold = 1; v->even_for = 20; v->even_by = 3.2; v->duck = v->duck_to = 1; atomic_init(&v->lag, v->slack);
    return v;
}
void live_free(Live *v) {
    if (!v) return;
    uint64_t all[6] = { v->now, v->old, v->soon, v->gone, atomic_exchange(&v->next, 0), atomic_exchange(&v->back, 0) };
    for (int i = 0; i < 6; i++) if (all[i]) voice_free(all[i]);
    free(v->up.w); free(v->down.w); free(v->rec); free(v->song_down.w); free(v->sl); free(v);
}
double live_late(const Live *v) { return (v->loose ? atomic_load(&v->lag) : v->slack) * v->rate_out / v->rate_in + atomic_load(&v->now_late) * v->rate_out / 48000; }

int live_song(Live *v, SongFill fill, uint64_t side, uint64_t desk) {
    v->sl = calloc(PAST * 4, sizeof(float)); if (!v->sl) return 0;
    v->sr = v->sl + PAST; v->pairs = v->sr + PAST;
    if (v->rate_out != 48000) v->song_down = taps_new(48000, v->rate_out);
    // What one block needs has to fit, with what the converter looks back and ahead.
    if (v->block * 48000.0 / v->rate_out + 2 * v->song_down.half + 2 > PAST) return 0;
    atomic_store(&v->song, 0.5f); v->song_at = 0; v->side = side; v->desk = desk; v->fill = fill;
    return 1;
}
void live_song_level(Live *v, double g) { PUT(&v->song, g > 0 ? (float)fmin(g, 1) : 0); }
double live_song_place(const Live *v) { return (double)v->song_out * 48000 / v->rate_out; }
// What a block needs of the song, asked for in one go, so that its queues and its lending go on as with Studio's own card.
static void song_for(Live *v, uint32_t n) {
    double last = (double)(v->song_out + n - 1) * 48000 / v->rate_out;
    uint64_t want = v->song_down.w ? (uint64_t)floor(last) + v->song_down.half + 1 : v->song_out + n;
    if (want <= v->song_made) return;
    uint32_t many = (uint32_t)(want - v->song_made);
    if (want - v->song_made > PAST) return;    // longer than was agreed: card.c lets none through
    memset(v->pairs, 0, 2 * many * sizeof(float)); v->fill(v->side, v->desk, v->pairs, 2 * (size_t)many);
    for (uint32_t i = 0; i < many; i++) {
        // What is no number would otherwise be in every frame the converter makes of it, and take the own voice with it.
        float l = v->pairs[2 * i], r = v->pairs[2 * i + 1];
        v->sl[(v->song_made + i) & (PAST - 1)] = fabsf(l) <= 4 ? l : 0; v->sr[(v->song_made + i) & (PAST - 1)] = fabsf(r) <= 4 ? r : 0;
    }
    v->song_made = want;
}

void live_chain(Live *v, uint64_t chain, uint32_t late) {
    live_tidy(v);
    // One that was never taken is put away here.
    uint64_t was = atomic_exchange(&v->next, 0);
    if (was) voice_free(was);
    PUT(&v->next_late, late);
    PUT(&v->next, chain);
}
int live_turn(Live *v, uint64_t chain, uint32_t knob, float value) {
    if (!chain) return 0;
    uint32_t in = atomic_load_explicit(&v->turns_in, memory_order_relaxed); if (in - GET(&v->turns_out) >= TURNS) return 0;
    v->turns[in & (TURNS - 1)] = (Turn){ chain, knob, value }; PUT(&v->turns_in, in + 1); return 1;
}
int live_chained(const Live *v) { return atomic_load(&v->next) ? 1 : GET(&v->chained); }
void live_tidy(Live *v) { uint64_t b = atomic_exchange(&v->back, 0); if (b) voice_free(b); }
void live_go(Live *v) { uint32_t a = GET(&v->ask); PUT(&v->ask, a + ((a & 1) ? 2 : 1)); }
void live_halt(Live *v) { uint32_t a = GET(&v->ask); if (a & 1) PUT(&v->ask, a + 1); }
void live_level(Live *v, double db) { PUT(&v->voice, !(db > -40) ? 0 : (float)pow(10, fmin(db, LISTEN_MOST) / 20)); }
void live_way(Live *v, int way) { if (v->never || way < WAY_OFF || way > WAY_HERE) way = WAY_OFF; if (way != GET(&v->hears)) live_listen(v, 0); PUT(&v->hears, way); }
void live_behind(Live *v, int on) { PUT(&v->behind, on != 0); }
void live_test(Live *v) { if (v->never) return; PUT(&v->test_ends, 0); atomic_store(&v->testing, (float)TEST_FOR); atomic_fetch_add(&v->tests, 1); }
void live_test_ends(Live *v) { PUT(&v->test_ends, 1); }
static int heard(Live *v) { return !v->never && GET(&v->hears) == WAY_HERE && !GET(&v->behind); }
void live_listen(Live *v, int on) { if (v->never) on = 0; if (on) { live_level(v, LISTEN_FIRST); PUT(&v->howled, 0); } PUT(&v->listen, on != 0); }
double live_pull(double from, double to) { return from < 0 && to > 0 ? 0 : fmin(to, LISTEN_MOST); }
void live_leave(Live *v) { PUT(&v->leave, 1); }
int live_still(Live *v) { return GET(&v->done) == GET(&v->ask) && !(GET(&v->ask) & 1) && !GET(&v->recs); }

static void top(_Atomic float *p, float x) { if (x > atomic_load_explicit(p, memory_order_relaxed)) atomic_store_explicit(p, x, memory_order_relaxed); }

void live_tells(Live *v, double song) {
    uint32_t t = atomic_load_explicit(&v->told, memory_order_relaxed); atomic_store(&v->told, t + 1);
    atomic_store(&v->told_first, atomic_load_explicit(&v->came, memory_order_relaxed)); atomic_store(&v->told_song, song); atomic_store(&v->told, t + 2);
}
void live_in(Live *v, const float *x, uint32_t n, double when) {
    uint64_t came = atomic_load_explicit(&v->came, memory_order_relaxed);
    float most = 0;
    for (uint32_t i = 0; i < n; i++) {
        float s = fabsf(x[i]) < 16.0f ? x[i] : 0.0f;
        if (fabsf(s) > most) most = fabsf(s);
        v->ring[(came + i) & (RING - 1)] = s;
    }
    PUT(&v->came, came + n);
    top(&v->top_in, most);
    // The recording: what came in, untouched.
    uint32_t ask = GET(&v->ask);
    if (ask != v->in_seen) {
        v->in_seen = ask;
        int on = (ask & 1) && GET(&v->record);
        if (on) atomic_store(&v->sung_time, when);
        PUT(&v->recs, on);
    }
    if (GET(&v->recs)) {
        uint64_t in = atomic_load_explicit(&v->rec_in, memory_order_relaxed);
        if (in + n - GET(&v->rec_out) > REC) atomic_fetch_add(&v->rec_lost, n);
        else {
            for (uint32_t i = 0; i < n; i++) v->rec[(in + i) & (REC - 1)] = x[i];
            PUT(&v->rec_in, in + n);
        }
    }
}

// Tells the chains where the song was when these 16 frames were sung. The clocks are read once a block and are a little rough, but a chain takes
// every step that is no row for a jump: so the rows are counted on, as long as the count is right to within two rows.
static void placed(Live *v, double pos) {
    if (!v->chain_at || !v->where) return;
    double s;
    if (v->loose) {
        // Being written just now: the last one is as good.
        uint32_t t = atomic_load(&v->told); uint64_t f = atomic_load(&v->told_first); double g = atomic_load(&v->told_song);
        if (!(t & 1) && t && atomic_load(&v->told) == t) { v->tells_first = f; v->tells_song = g; }
        s = isfinite(v->tells_song) ? v->tells_song + (pos - (double)v->tells_first) * 48000 / v->rate_in : -1;
    } else s = (double)v->song_first * 48000 / v->rate_out + (pos - (double)v->in_first) * 48000 / v->rate_in - v->way * 48000;
    int64_t is = s >= 0 && s < 9e15 ? v->where(v->side, v->desk, llround(s)) : -1, next = v->row_at + CELL;
    v->row_at = is < 0 ? -1 : v->row_at >= 0 && llabs(is - next) <= 2 * CELL ? next : is;
    if (v->now) v->chain_at(v->now, v->row_at);
    if (v->old) v->chain_at(v->old, v->row_at);
}
static void turned(Live *v) {
    uint32_t out = atomic_load_explicit(&v->turns_out, memory_order_relaxed);
    for (; out != GET(&v->turns_in); out++) {
        const Turn t = v->turns[out & (TURNS - 1)];
        // It is not here yet: this knob and all after it wait for it, a tenth of a second at most.
        if (t.chain == GET(&v->next)) break;
        if (v->chain_turn && t.chain && (t.chain == v->now || t.chain == v->old || t.chain == v->soon)) v->chain_turn(t.chain, t.knob, t.value);
    }
    PUT(&v->turns_out, out);
}
// 16 frames through a chain and past it, both equally late.
static void through(uint64_t chain, uint32_t late, Live *v, const float *x, float a, float by, float *l, float *r) {
    float cl[CELL] = { 0 }, cr[CELL] = { 0 };
    if (!chain) { a = 0; by = 0; }
    else if (voice_play(chain, x, CELL, cl, CELL, cr, CELL)) atomic_fetch_add_explicit(&v->played, 1, memory_order_relaxed);
    else { a = 0; by = 0; atomic_fetch_add_explicit(&v->refused, 1, memory_order_relaxed); }
    for (int n = 0; n < CELL; n++) {
        // Nothing a chain gives is taken above 12 dB over full scale, and what is no number is silence.
        if (!(fabsf(cl[n]) <= 4)) cl[n] = cl[n] > 0 ? 4 : cl[n] < 0 ? -4 : 0; if (!(fabsf(cr[n]) <= 4)) cr[n] = cr[n] > 0 ? 4 : cr[n] < 0 ? -4 : 0;
        float d = v->dry[(v->cells * CELL + n - late) & 255], m = a + by * (n + 1);
        l[n] = d + m * (cl[n] - d);
        r[n] = d + m * (cr[n] - d);
    }
}

// Does it howl? A chain holds a howl at an even level, so loudness does not tell. What tells: the input stays even
// for a second, and then it follows what goes out: 150 ms 12 dB softer, and the input is down; back again, and the
// input rises at once; three times in a row. A note that ends goes down once and does not come back in step.
// After each no the next question waits twice as long, 6 s to 48; louder, or another chain, and it is 6 again.
// The second sign: the own voice asks for a good deal more than its ceiling allows, for half a second. That is a loud howl, or only
// somebody who sings loudly with the slider far up. So nothing goes out, and the input has to be down after 150 ms. Then it
// stays silent for longer than anybody pauses between words or strokes: 450 ms, the second time 550, the third 700. A howl
// cannot come back by itself while nothing goes out; whoever raps or plays can, and the first sound of theirs ends the
// silence and the question. It has to come back and die like this three times. After each no it is not asked again for
// 6 s, then 12, to 48. A howl whose way round is 110 ms and more is not found: it is not yet down after 150 ms.
// 1: a question is running.
static int mutes(Live *v, double e) {
    if (v->mute) {
        static const int down[3] = { 10, 12, 15 };   // parts of 50 ms
        v->mute++; int gone = e < v->loud_before * 0.01;
        if (v->mute >= 4) {
            if (!gone) { v->mute = 0; v->suspect = 0; v->mute_wait = v->mute_pause; v->mute_pause = v->mute_pause < 480 ? 2 * v->mute_pause : 960; }
            else if (v->mute >= down[v->suspect]) { v->mute = 0; v->since = 0; if (++v->suspect >= 3) { v->suspect = 0; PUT(&v->howled, 1); PUT(&v->listen, 0); } }
            if (!v->mute) { v->duck_to = 1; v->back_soft = 1; atomic_store(&v->held, 0); v->have = 0; }
        }
        return 1;
    }
    memmove(v->lately, v->lately + 1, 3 * sizeof(double)); v->lately[3] = e;
    if (v->suspect && ++v->since > 200) v->suspect = 0;
    if (v->mute_wait > 0) { v->mute_wait--; atomic_store(&v->held, 0); return 0; }
    if (v->asking || !atomic_exchange(&v->held, 0)) return 0;
    v->loud_before = fmax(fmax(v->lately[0], v->lately[1]), fmax(v->lately[2], v->lately[3])); v->mute = 1; v->duck_to = 0; atomic_fetch_add(&v->mutes, 1);
    return 1;
}
static void dip(Live *v, double e) { v->before = e; v->asking = 1; v->probe = 0; v->duck_to = 0.25f * v->hold; v->back_soft = 0; }
static void asks(Live *v, const float *x) {
    for (int n = 0; n < CELL; n++) v->sum += x[n] * (double)x[n];
    if (++v->part < 150) return;
    double e = v->sum / (150 * CELL); v->sum = 0; v->part = 0;
    // In a test only once all is silent: while it still fades, letting go of a question would let the voice out.
    if (v->listen_at < 0.01f || v->test_at == 0) { v->have = 0; v->asking = 0; v->sure = 0; v->duck_to = 1; v->wait = 0; v->pause = 60; v->mute = v->suspect = v->mute_wait = 0; v->mute_pause = 120; memset(v->lately, 0, sizeof v->lately); atomic_store(&v->held, 0); return; }
    if (mutes(v, e)) return;
    if (v->wait > 0) v->wait--;
    if (v->asking) {
        v->probe++;
        int no = 0, down = v->sure ? 5 : 3, up = down + 5;   // the first dip is short, for the sake of a singer; what follows waits for long ways round as well
        if (v->probe == down) { v->duck_to = 1; v->down_at = e; no = e > v->before * 0.25; }
        int slow = v->patient && v->probe >= up && v->down_at < v->before * 0.01 && v->probe < up + 40 && e < v->before * 0.25;
        if (v->probe >= up && !slow) {
            no = e < v->before * 0.01 || e < v->down_at * 2.5;
            if (!no && ++v->sure >= 3) { PUT(&v->howled, 1); PUT(&v->listen, 0); v->asking = 0; v->sure = 0; v->have = 0; }
            else if (!no) dip(v, e);
        }
        if (no) { v->asking = 0; v->sure = 0; v->have = 0; v->pause = v->pause < 480 ? 2 * v->pause : 960; v->wait = v->pause; }
        return;
    }
    const int last = v->even_for - 1; memmove(v->lies, v->lies + 1, (size_t)last * sizeof(double)); v->lies[last] = e; if (v->have <= last) v->have++;
    float loud = atomic_load_explicit(&v->voice, memory_order_relaxed); if (loud > v->was_loud * 1.1f || v->fade > 0) { v->wait = 0; v->pause = 60; } v->was_loud = loud;
    if (v->have <= last || v->wait) return;
    double low = e, high = e; for (int i = 0; i < last; i++) { low = fmin(low, v->lies[i]); high = fmax(high, v->lies[i]); }
    if (low > 1e-5 && high < v->even_by * low) { dip(v, (v->lies[last - 1] + e) / 2); atomic_fetch_add(&v->probes, 1); }
}

// No time is left in this block, and what is not done in it costs the take: so the chain is silent, 16 frames down and later 16 up. The third
// block of this kind within a second, and the chain goes; the bare sound comes up from nothing.
static void hush(Live *v, float *l, float *r) {
    for (int n = 0; n < CELL; n++) { float w = 1 - (n + 1) / (float)CELL; l[n] = w * v->last_l; r[n] = w * v->last_r; }
    v->last_l = v->last_r = 0; v->hushed = 1;
    if (v->until == v->short_in) return;
    atomic_fetch_add_explicit(&v->hushes, 1, memory_order_relaxed);
    v->short_in = v->until; const uint64_t half = (v->until - v->began) / 2;
    // One slow row is soon forgotten, however slow it was: the next block tries again.
    v->row_took /= 2; if (v->row_took > half) v->row_took = half;
    const int third = v->shorts[0] && v->cells - v->shorts[0] < 48000 / CELL; v->shorts[0] = v->shorts[1]; v->shorts[1] = v->cells;
    if (third) { v->gone = v->now; v->now = 0; PUT(&v->now_late, 0); v->fade = 0; v->rise = 0; v->shorts[0] = v->shorts[1] = 0; v->row_took = 0; PUT(&v->fell, 1); }
}
// Two cards, and too little came in: silence, 16 frames down and later 16 up, and not the last of the input over and over.
static void dries(Live *v) {
    for (int n = 0; n < CELL; n++) { float w = v->dried ? 0 : 1 - (n + 1) / (float)CELL; v->pl[(v->made + n) & (PAST - 1)] = w * v->last_l; v->pr[(v->made + n) & (PAST - 1)] = w * v->last_r; }
    v->last_l = v->last_r = 0; v->made += CELL; v->dried = 1; v->hushed = 1;
}
static void cell(Live *v) {
    float x[CELL]; const double pos = v->pos_up; const int shut = v->never || (v->listen_at == 0 && !heard(v));
    for (int n = 0; n < CELL; n++) {
        if (v->up.w) { x[n] = between(&v->up, v->ring, RING - 1, v->pos_up); if (v->loose) v->pos_up += v->step_up * (1 + v->drift); else v->pos_up = v->up_from + (double)++v->ups * v->rate_in / 48000; }
        else { x[n] = v->ring[(uint64_t)v->pos_up & (RING - 1)]; v->pos_up += 1; }
        if (shut) x[n] = 0;    // nothing of it goes on, not even into a room that would still ring later
        v->dry[(v->cells * CELL + n) & 255] = x[n];
    }
    asks(v, x);
    // Another chain runs unheard for 85 ms, until its doubles and compressors are in the middle of the voice, and comes in over 21. The one before is put down for the window to free.
    if (v->old && v->fade == 0) {
        uint64_t none = 0;
        if (atomic_compare_exchange_strong(&v->back, &none, v->old)) v->old = 0;
    }
    if (v->gone) { uint64_t none = 0; if (atomic_compare_exchange_strong(&v->back, &none, v->gone)) v->gone = 0; }
    if (!v->old && !v->gone && !v->soon && v->fade == 0 && GET(&v->next)) {
        // Taken only if it still is the one whose lateness was read.
        uint64_t c = GET(&v->next); uint32_t late = GET(&v->next_late);
        PUT(&v->chained, 1);    // before it leaves `next`: whoever asks in between is not told of the one before
        if (c && atomic_compare_exchange_strong(&v->next, &c, 0)) { v->soon = c; v->soon_late = late; v->tries = 0; }
    }
    if (v->soon) {
        // The window may be turning a knob of one of the two just now: then they are asked again with the next cell, for 20 ms at most.
        uint64_t c = v->soon; uint32_t late = v->soon_late;
        if (!v->now || !v->chain_after || v->chain_after(c, v->now) || ++v->tries >= 64) { v->soon = 0; v->old = v->now; v->old_late = v->now_late; v->now = c; v->now_late = late; v->old_rise = v->rise; v->rise = 1; v->was = v->is = 0; v->fade = v->old || v->listen_at > 0 ? 64 + 256 : 0; PUT(&v->fell, 0); }
    }
    turned(v);
    placed(v, pos);
    float goal = atomic_load_explicit(&v->amount, memory_order_relaxed), by = (goal - v->amount_at) * 0.06f / CELL;
    if (fabsf(goal - v->amount_at) < 1e-4f) { by = 0; v->amount_at = goal; }
    float l[CELL], r[CELL];
    // Only if one more like the last still fits.
    const int counts = v->until && (v->now || v->old); const uint64_t from = counts ? mach_absolute_time() : 0;
    if (counts && from + v->row_took > v->until) { hush(v, l, r); goto out; }
    through(v->now, v->now_late, v, x, v->amount_at, by, l, r);
    const float k = v->rise; if (v->rise < 1) v->rise = fminf(1, v->rise + CELL / 24000.0f);
    if (k < 1) for (int n = 0; n < CELL; n++) { float g = k + (v->rise - k) * (n + 1) / CELL; l[n] *= g; r[n] *= g; }
    if (v->fade > 0) {
        float a[CELL], b[CELL];
        through(v->old, v->old_late, v, x, v->amount_at, by, a, b);
        if (v->old_rise < 1) for (int n = 0; n < CELL; n++) { a[n] *= v->old_rise; b[n] *= v->old_rise; }
        if (v->fade > 64) for (int n = 0; n < CELL; n++) { v->was += a[n] * (double)a[n] + b[n] * (double)b[n]; v->is += l[n] * (double)l[n] + r[n] * (double)r[n]; }
        for (int n = 0; n < CELL; n++) {
            float w = fminf(1, (v->fade - (n + 1) / (float)CELL) / 64.0f);
            l[n] += w * (a[n] - l[n]); r[n] += w * (b[n] - r[n]);
        }
        v->fade--;
        if (v->fade == 64) v->rise = v->is > v->was ? (float)sqrt(v->was / v->is) : 1;
    }
    if (counts) v->row_took = mach_absolute_time() - from;
    if (v->hushed) { for (int n = 0; n < CELL; n++) { l[n] *= (n + 1) / (float)CELL; r[n] *= (n + 1) / (float)CELL; } v->hushed = 0; }
    v->last_l = l[CELL - 1]; v->last_r = r[CELL - 1];
out:
    v->amount_at += by * CELL;
    for (int n = 0; n < CELL; n++) { v->pl[(v->made + n) & (PAST - 1)] = l[n]; v->pr[(v->made + n) & (PAST - 1)] = r[n]; }
    v->made += CELL;
    v->cells++;
    PUT(&v->chained, GET(&v->fell) ? 3 : v->fade > 0 || v->soon ? 1 : v->now ? 2 : 0);
}

// Whoever set it and wherever it came from: a level is a number from 0 to `most`, or 0.
static float within(float x, float most) { return x > 0 ? fminf(x, most) : 0; }
// Both sides under a ceiling: down at once, back in a tenth of a second.
static void under(float *a, float *b, float ceiling, float *hold, float down) {
    float t = fmaxf(fabsf(*a), fabsf(*b)), may = t > ceiling ? ceiling / t : 1.0f;
    *hold += down * (1.0f - *hold); if (may < *hold) *hold = may;
    *a *= *hold; *b *= *hold;
}

static int enough(Live *v, uint64_t came) { return need_in(v, v->pos_up + (CELL - 1) * v->step_up * (1 + v->drift)) <= (int64_t)came; }

void live_out(Live *v, float *l, float *r, uint32_t n, double when) {
    uint64_t came = GET(&v->came);
    if (v->loose) {
        // How much lies ready, held steady by reading a little faster or slower: at most 1 in 1000.
        double lies = (double)came - v->pos_up, want = v->slack;
        if (v->level < 0) v->level = lies;
        // While nobody listens or records, the right distance is taken at once.
        if (v->listen_at == 0 && !GET(&v->recs) && fabs(v->level - want) > v->block / 2.0 && (double)came - want >= 0) { v->pos_up = (double)came - want; lies = v->level = want; }
        if (lies > want + 4.0 * v->block + 512) { dries(v); v->pos_up = (double)came - want; v->level = want; atomic_fetch_add(&v->gaps, 1); }
        v->level += 0.01 * (lies - v->level);
        double d = (v->level - want) * 2e-6;
        atomic_store_explicit(&v->lag, v->level, memory_order_relaxed);
        v->drift = d > 1e-3 ? 1e-3 : d < -1e-3 ? -1e-3 : d;
    }
    uint32_t ask = GET(&v->ask);
    if (ask != v->out_seen) {
        v->out_seen = ask;
        if (ask & 1) { v->place = 0; atomic_store(&v->at, 0); v->run_at = 0; v->take_in = 0; v->take_at = 0; v->run_to = 1; atomic_store(&v->heard_time, when); PUT(&v->runs, 1); PUT(&v->done, ask); }
        else v->run_to = 0;
    }
    // Stopped: 5 ms down, and only then are the sounds given back.
    if (v->run_to == 0 && v->run_at == 0) { PUT(&v->runs, 0); PUT(&v->done, v->out_seen); }
    int runs = GET(&v->runs);
    const Sound *beat = runs ? GET(&v->beat_sound) : NULL, *take = runs ? GET(&v->take_sound) : NULL;
    int64_t shift = atomic_load_explicit(&v->take_shift, memory_order_relaxed);
    float listen = GET(&v->listen) && heard(v) ? 1.0f : 0.0f, goal_v = within(GET(&v->voice), 3.99f), goal_b = within(atomic_load(&v->beat), 2), goal_t = within(atomic_load(&v->take), 8);
    const float down = (float)(1 - exp(-1 / (0.1 * v->rate_out)));
    const float slow = (float)(1 / (0.5 * v->rate_out));
    uint32_t tests = GET(&v->tests); if (tests != v->tested) { v->tested = tests; v->test_left = TEST_FOR * v->rate_out; }
    const int ends = GET(&v->test_ends); if (ends) v->test_left = 0;
    v->song_first = v->song_out;
    const float goal_s = within(atomic_load(&v->song), 1); if (v->fill && n) song_for(v, n);
    float most = 0, least = 1; int leave = GET(&v->leave); const float leave_by = (float)(1 / (0.01 * v->rate_out));
    for (uint32_t i = 0; i < n; i++) {
        while ((int64_t)v->made < need_48(v, v->pos_down)) {
            if (v->dried) { const double lies = (double)came - v->pos_up; if (lies < v->slack) { dries(v); continue; } v->pos_up = (double)came - v->slack; v->level = v->slack; }
            if (!enough(v, came)) {
                // Too little came in: a gap, and more is laid in front from here on.
                if (v->loose) { if (!v->dried) atomic_fetch_add(&v->gaps, 1); dries(v); continue; }
                atomic_fetch_add(&v->gaps, 1);
                v->pos_up = (double)came - v->slack - v->block;
                if (v->pos_up < 0) { v->pos_up = 0; memset(v->pl, 0, sizeof v->pl); memset(v->pr, 0, sizeof v->pr); v->made += CELL; v->up_from = 0; v->ups = 0; continue; }
                v->up_from = v->pos_up; v->ups = 0;
            }
            v->dried = 0; cell(v);
        }
        float vl, vr;
        if (v->down.w) { vl = between(&v->down, v->pl, PAST - 1, v->pos_down); vr = between(&v->down, v->pr, PAST - 1, v->pos_down); }
        else { vl = v->pl[(uint64_t)v->pos_down & (PAST - 1)]; vr = v->pr[(uint64_t)v->pos_down & (PAST - 1)]; }
        v->pos_down = (double)++v->outs * 48000 / v->rate_out;
        // Every knob goes there in about 10 ms, but the own voice gets louder slowly: from nothing to all of it in half a second.
        v->listen_at += fminf(slow, 0.002f * (listen - v->listen_at)); if (listen == 0 && v->listen_at < 1e-5f) v->listen_at = 0;
        v->voice_at += fminf(slow, 0.002f * (goal_v - v->voice_at)); v->beat_at += 0.002f * (goal_b - v->beat_at); v->take_at += fminf(slow, 0.002f * (goal_t - v->take_at));
        // After a silence the voice comes back over a quarter of a second, not at once.
        v->duck += fminf(v->back_soft ? 2 * slow : 1, 0.004f * (v->duck_to - v->duck));
        float g = v->listen_at * v->voice_at * v->duck, a = g * vl, b = g * vr;
        under(&a, &b, fminf(VOICE_TOP, v->voice_at) * v->listen_at * v->duck, &v->voice_hold, down);
        // A test: silent only once nothing is left of either; from then on the time counts.
        if (v->test_left > 0) { v->test_at = fmaxf(0, v->test_at - leave_by); v->test_song = fmaxf(0, v->test_song - leave_by); if (v->test_at == 0 && v->test_song == 0) v->test_left--; }
        else { if (v->test_at < 1) v->test_at = fminf(1, v->test_at + slow); if (v->test_song < 1) v->test_song = fminf(1, v->test_song + (ends ? leave_by : slow)); }
        if (runs) {
            int64_t p = v->place++;
            float to = v->run_to, by = 1.0f / (0.005f * (float)v->rate_out);
            v->run_at = v->run_at < to ? fminf(to, v->run_at + by) : fmaxf(to, v->run_at - by);
            float ml = 0, mr = 0, g_b = v->run_at * v->beat_at, g_t = v->run_at * v->take_at;
            if (beat && p < (int64_t)beat->n) { ml = g_b * beat->l[p]; mr = g_b * beat->r[p]; }
            int64_t q = p + shift;
            if (take && q >= 0 && q < (int64_t)take->n) {
                float tl = g_t * v->take_in * take->l[q], tr = g_t * v->take_in * take->r[q];
                under(&tl, &tr, fminf(VOICE_TOP, v->take_at) * v->take_in, &v->take_hold, down); a += tl; b += tr;
            }
            under(&a, &b, VOICE_TOP, &v->both_hold, down); a = a * v->test_at + ml * v->test_song; b = b * v->test_at + mr * v->test_song;
            if (take && v->take_in < 1) v->take_in = fminf(1, v->take_in + slow);
        } else { a *= v->test_at; b *= v->test_at; }
        if (v->fill) {
            double p = (double)v->song_out * 48000 / v->rate_out; v->song_at += 0.002f * (goal_s - v->song_at);
            const float up = v->song_at * v->test_song;
            a += up * (v->song_down.w ? between(&v->song_down, v->sl, PAST - 1, p) : v->sl[v->song_out & (PAST - 1)]);
            b += up * (v->song_down.w ? between(&v->song_down, v->sr, PAST - 1, p) : v->sr[v->song_out & (PAST - 1)]);
            v->song_out++;
        }
        if (!(fabsf(a) < 100.0f)) a = 0;
        if (!(fabsf(b) < 100.0f)) b = 0;
        // The guard at the end: never above ALL_TOP; down at once, back in a tenth of a second.
        float t = fabsf(a) > fabsf(b) ? fabsf(a) : fabsf(b), may = t > ALL_TOP ? ALL_TOP / t : 1.0f;
        v->hold += down * (1.0f - v->hold);
        if (may < v->hold) v->hold = may;
        // The ceiling takes 4 dB and more for half a second, small pauses aside: `mutes` has to find out why.
        if (v->voice_hold < 0.6f && v->listen_at > 0) { v->hot += 2; if (v->hot > (int)v->rate_out) { atomic_store_explicit(&v->held, 1, memory_order_relaxed); v->hot = 0; } } else if (v->hot > 0) v->hot--;
        if (leave) { v->out_at += leave_by; if (v->out_at >= 1) { v->out_at = 1; PUT(&v->left, 1); } a *= 1 - v->out_at; b *= 1 - v->out_at; t *= 1 - v->out_at; }
        l[i] = a * v->hold; r[i] = b * v->hold;
        if (v->hold < least) least = v->hold;
        t *= v->hold; if (t > most) most = t;
    }
    atomic_store_explicit(&v->testing, (float)(v->test_left > 0 ? v->test_left / v->rate_out : 0), memory_order_relaxed);
    top(&v->top_out, most);
    if (least < atomic_load_explicit(&v->least, memory_order_relaxed)) atomic_store_explicit(&v->least, least, memory_order_relaxed);
    if (runs && v->run_to > 0) {
        int64_t end = 0;
        if (!GET(&v->record)) {
            if (beat) end = (int64_t)beat->n;
            if (take && (int64_t)take->n - shift > end) end = (int64_t)take->n - shift;
            if (v->place >= end) { v->run_to = v->run_at = 0; PUT(&v->runs, 0); }
        }
    }
    atomic_store_explicit(&v->at, v->place, memory_order_relaxed);
}
