// One chain in the place of another, its knobs, and one that is too much work. With made-up chains and the card of memory; opens no device and plays nothing.
//   check_chain
#include "card.c"
#include "studio.c"
static int fine, bad;
#define OK(good, ...) do { if (good) { fine++; printf("  ok   "); } else { bad++; printf("  FAIL "); } printf(__VA_ARGS__); puts(""); fflush(stdout); } while (0)

// ---- made-up chains: a handle is 100 times a number of its own and a kind. 1 as it comes, 2 twelve dB louder, 3 silence, 4 a sixth, 5 too much work from the first row, 6 one that is once in a while
enum { MANY = 64 }; static float knob[MANY]; static int freed[MANY], turned_in[MANY], refused, busy; static double works = 0; static int asks_now, asked_wrong; static uint64_t h_of(void);
static void work(double us) { uint64_t a = mach_absolute_time(); while (seconds(mach_absolute_time() - a) * 1e6 < us) {} }
_Bool voice_play(uint64_t h, const float *x, size_t n, float *l, size_t ln, float *r, size_t rn) {
    (void)ln; (void)rn; const int k = (int)(h % 100), me = (int)(h / 100); if (freed[me]) busy++;
    const float g = k == 2 ? 4 : k == 3 ? 0 : k == 4 ? 1.0f / 6 : 1; for (size_t i = 0; i < n; i++) l[i] = r[i] = x[i] * g * (1 + knob[me]);
    if (asks_now && pz_input_chained(h_of()) == 3) asked_wrong++;
    if (k == 5) work(700); if (k == 6) work(works); return 1;
}
_Bool voice_free(uint64_t h) { if (freed[h / 100]++) busy++; return 1; }
static _Bool turn(uint64_t h, uint32_t k, float v) { if (freed[h / 100]) { busy++; return 0; } if (k == 7) { knob[h / 100] = v; turned_in[h / 100]++; } return 1; }
static uint64_t made(int kind) { static int next = 1; int me = next++ % MANY; knob[me] = 0; freed[me] = turned_in[me] = 0; return (uint64_t)(100 * me + kind); }

static void fill(uint64_t s, uint64_t d, float *o, size_t n) { (void)s; (void)d; memset(o, 0, n * sizeof *o); }
static float *dry_; static size_t dry_n; static uint64_t next_frame; static int missing;
static void dry(uint64_t to, const float *x, size_t n, uint64_t frame, double song, double way) { (void)to; (void)song; (void)way; if (dry_n && frame != next_frame) missing++; next_frame = frame + n; if (dry_n + n < 4 << 20) { memcpy(dry_ + dry_n, x, 4 * n); dry_n += n; } }

enum { B = 64 }; static uint64_t h, now_; static double rate; static float *kept, *sung; static size_t n_; static double worst; static int late_;
static uint64_t h_of(void) { return h; }
static void on(double r) { rate = r; now_ = 0; n_ = dry_n = 0; missing = 0; worst = 0; late_ = 0; h = pz_input_new(); pz_input_turns(h, turn); pz_input_start_memory(h, r, 1, 0, B, 0.006, 0, fill, 0, 0, dry, 0); IN->card.live->even_by = 0; /* a tone that never changes is no howl here */ pz_input_way(h, 2); pz_input_listen(h, 1); pz_input_level(h, 0); }
static void off(void) { pz_input_stop(h); pz_input_free(h); }
static void go(double s, float loud) { for (int k = (int)(s * rate / B); k > 0; k--) { float x[B], o[2 * B]; for (int i = 0; i < B; i++, now_++) x[i] = loud * (float)sin(2 * M_PI * 220 * (double)now_ / rate);
    uint64_t a = mach_absolute_time(); pz_input_turn(h, x, B, o, 2 * B, 0); double t = seconds(mach_absolute_time() - a) / (B / rate); worst = fmax(worst, t); late_ += t > 1;
    for (int i = 0; i < B; i++) { sung[n_] = x[i]; kept[n_++] = o[2 * i]; } } }
static double most(double from, double to) { double m = 0; for (size_t i = (size_t)(from * rate); i < (size_t)(to * rate); i++) m = fmax(m, fabs(kept[i])); return m; }
static double step(double from, double to) { double m = 0; for (size_t i = (size_t)(from * rate) + 1; i < (size_t)(to * rate); i++) m = fmax(m, fabs(kept[i] - kept[i - 1])); return m; }
static double time_(void) { return (double)n_ / rate; }

int main(void) {
    kept = malloc(16 << 20); sung = malloc(16 << 20); dry_ = malloc(16 << 20); static const char *N[5] = { "", "as it comes", "12 dB louder", "silence", "16 dB softer" };
    const float loud = 0.05f;    // far below the ceiling, so that nothing but the change is seen
    static const double rates[3] = { 48000, 44100, 96000 };
    for (int q = 0; q < 3; q++) for (int a = 0; a < 5; a++) for (int b = 1; b < 5; b++) { if (a == b || (q && (a > 1 || b != 2))) continue; int again = 0;
        // This is about sound, not about time: if the Mac held this program up meanwhile, the chain was silent for a moment as it should be, and it is tried again.
    anew: on(rates[q]); if (a) { pz_input_chain(h, made(a), 0); } go(1.6, loud); double t = time_(), before = most(t - 0.2, t), s0 = step(t - 0.2, t);
        pz_input_chain(h, made(b), 0); go(1.5, loud); double after = most(time_() - 0.2, time_()), s1 = step(time_() - 0.2, time_()), first = most(t, t + 0.08), all = most(t, time_()), s = step(t, time_()), up = 0, least = 1; for (double u = t; u < time_() - 0.03; u += 0.005) up = fmax(up, most(u + 0.015, u + 0.02) - most(u, u + 0.005)); for (double u = t; u < time_() - 0.02; u += 0.005) least = fmin(least, most(u, u + 0.006));
        if (atomic_load(&IN->card.live->hushes) && ++again < 20) { off(); goto anew; }
        OK(first <= 1.03 * before + 1e-5 && all <= 1.03 * fmax(before, after) + 1e-5 && s <= 1.1 * fmax(s0, s1) + 1e-5 && least >= 0.9 * fmin(before, after) && pz_input_chained(h) == 2 && up <= 0.045 * after + 5e-5,
           "%.0f Hz, %s to %s: %.4f to %.4f; the first tenth of a second %.4f, never above %.4f nor under %.4f, at most %.4f up in 15 ms, no crack (%.5f of %.5f)", rate, a ? N[a] : "bare", N[b], before, after, first, all, least, up, s, fmax(s0, s1)); off(); }
    // One after the other, faster than they can come in: the last one is heard, and each is put away once.
    { on(48000); go(1, loud); uint64_t last = 0; int me[20]; for (int k = 0; k < 20; k++) { last = made(1 + k % 4); me[k] = (int)(last / 100); pz_input_chain(h, last, 0); go(0.011, loud); } last = made(1); pz_input_chain(h, last, 0); go(1.5, loud); double look[36]; pz_input_look(h, look, 36); go(0.1, loud); pz_input_look(h, look, 36); int gone = 0; for (int k = 0; k < 20; k++) gone += freed[me[k]] == 1; OK(gone == 20 && !busy && fabs(most(time_() - 0.1, time_()) - loud) < 0.001, "20 chains in a quarter of a second: 20 put away once each (%d), the last one is heard", gone); off(); OK(freed[last / 100] == 1 && !busy, "and the last one at the end"); }
    // Knobs: in order, also while the chain is on its way.
    { on(48000); pz_input_chain(h, made(1), 0); go(1.5, loud); uint64_t c = made(1); int me = (int)(c / 100); pz_input_chain(h, c, 0); int went = 0; for (int k = 1; k <= 200; k++) went += pz_input_chain_turn(h, c, 7, k / 200.0f); go(0.5, loud); int full = 0; for (int k = 0; k < 400; k++) full += !pz_input_chain_turn(h, c, 7, 1); go(0.1, loud); int again = pz_input_chain_turn(h, c, 7, 0.5f); pz_input_chain_turn(h, made(1), 7, 9); go(1, loud); double look[36]; pz_input_look(h, look, 36);
      OK(went == 200 && full == 400 - TURNS && again && turned_in[me] == 200 + TURNS + 1 && knob[me] == 0.5f && look[18] == 0 && !busy, "200 turns while it is on its way, then more than there is room for (%d refused), all in order; no row was refused", full); off(); }
    // A chain that never leaves the card its time.
    { double cost1 = pz_input_chain_cost(made(1)), cost5 = pz_input_chain_cost(made(5)), cost6; works = 60; cost6 = pz_input_chain_cost(made(6)); OK(cost1 < 0.02 && cost5 > 1.5 && cost6 > 0.15 && cost6 < 0.3, "what a chain costs: %.3f, %.2f and %.2f of the time", cost1, cost5, cost6); }
    static const double hard[3] = { 700, 260, 5000 };
    for (int q = 0; q < 3; q++) { on(48000); works = 0; pz_input_chain(h, made(4), 0); go(1.5, loud); uint64_t c = made(6); pz_input_chain(h, c, 0); go(1, loud); double t = time_(), before = most(t - 0.2, t); worst = 0; late_ = 0; works = hard[q]; int blocks = 0; while (pz_input_chained(h) != 3 && blocks++ < 200) go(64.0 / 48000 + 1e-9, loud); int late = late_; double w = worst; works = 0; double fell = time_(); go(1.5, loud); double look[36]; pz_input_look(h, look, 36); go(0.1, loud); double first = most(fell, fell + 0.05), all = most(t, time_());
      OK(pz_input_chained(h) == 3 && blocks <= 5 && (hard[q] > 1000 || late <= 0) && first < 0.35 * before && all <= 1.03 * before && fabs(most(time_() - 0.1, time_()) - loud) < 0.001 && step(t, time_()) < 0.0065 && freed[c / 100] == 0, "%.0f us a row: gone after %d blocks, the longest took %.2f of its time; the bare sound comes from nothing (%.4f in the first 50 ms), then %.4f of %.4f", hard[q], blocks, w, first, most(time_() - 0.1, time_()), before);
      pz_input_look(h, look, 36); OK(freed[c / 100] == 1 && dry_n == n_ && !missing && !memcmp(dry_, sung, 4 * n_), "   it is put away, and the take has every frame as it was sung (%zu)", dry_n);
      pz_input_chain(h, made(4), 0); go(1.5, loud); OK(pz_input_chained(h) == 2 && fabs(most(time_() - 0.1, time_()) - loud / 6) < 0.001, "   another one is heard again"); off(); }
    // The sound's thread is held up once, for longer than several blocks have: that is not the chain's work.
    for (int q = 0; q < 3; q++) { int fell = 0; double tops = 0; for (int us = 1000; us <= 12000; us += 1000) { on(rates[q]); works = 0; pz_input_chain(h, made(6), 0); go(1.5, loud); works = us; go(64 / rate + 1e-9, loud); works = 0; go(0.3, loud); fell += pz_input_chained(h) != 2; tops = fmax(tops, most(1.5, time_())); off(); } OK(!fell && tops <= 1.03 * loud, "%.0f Hz: one row of 1 to 12 ms, and the chain stays (%d fell)", rates[q], fell); }
    // The one after a chain that fell is not taken for it, whenever one asks.
    { int wrong = 0; for (int k = 0; k < 200; k++) { on(48000); works = 700; pz_input_chain(h, made(6), 0); for (int i = 0; i < 40 && pz_input_chained(h) != 3; i++) go(64.0 / 48000 + 1e-9, loud); asks_now = 1; asked_wrong = 0; works = 0; pz_input_chain(h, made(6), 0); go(0.02, loud); asks_now = 0; wrong += asked_wrong; off(); } OK(!wrong, "asked while the next one plays its first rows: never told of the one that fell (%d)", wrong); }
    // Once in a while a block runs short: that is no reason to let a chain go.
    { on(48000); works = 0; pz_input_chain(h, made(6), 0); go(1.5, loud); double t = time_(); for (int k = 0; k < 4; k++) { works = 1100; go(64.0 / 48000 + 1e-9, loud); works = 0; go(0.7, loud); } OK(pz_input_chained(h) == 2 && step(t, time_()) < 0.0065 && most(t, time_()) <= 1.03 * loud && dry_n == n_ && !memcmp(dry_, sung, 4 * n_), "a short block every 0.7 s, four times: the chain stays, no crack (%.5f), the take is whole", step(t, time_())); off(); }
    printf("%s: %d ok, %d failed\n", bad ? "NOT GOOD" : "ALL GOOD", fine, bad); return bad != 0;
}
