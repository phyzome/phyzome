// See level.h.
#include "level.h"
#include "live.h"
#include <math.h>
#include <stdlib.h>

int level_hardest(const float *x, size_t n, double rate, double *level, int *near_top) {
    float top = 0; int run = 0, clips = 0;
    for (size_t i = 0; i < n; i++) { float a = fabsf(x[i]); if (!(a < 16)) a = 0; if (a > top) top = a; run = a > 0.9995f ? run + 1 : 0; if (run > 2) clips = 1; }
    if ((double)n < 5.5 * rate) return LEVEL_SHORT;
    if (clips || top >= 1) return LEVEL_CLIPS;
    // Never a gain made from hiss or a shy try.
    if (top < 0.0005f) return LEVEL_NOTHING;
    if (top < 0.0316f) return LEVEL_SOFT;
    *level = 20 * log10(top); if (near_top) *near_top = top > 0.7f;
    return LEVEL_SET;
}
double level_front(double made_for, double level) {
    if (!(made_for <= 0 && made_for >= -60) || !isfinite(level)) return 1;
    return pow(10, fmin(made_for - fmin(fmax(level, -30.01), 24), 18.01) / 20);
}

// The two filters every loudness meter puts first, then 400 ms at a time without the silent and the much softer ones (ITU-R BS.1770).
static void weigh(const float *x, size_t n, double *out) {
    double a = 0, b = 0, c = 0, d = 0;
    for (size_t i = 0; i < n; i++) { double w = x[i] + 1.69065929318241 * a - 0.73248077421585 * b, y = 1.53512485958697 * w - 2.69169618940638 * a + 1.19839281085285 * b, u; b = a; a = w; u = y + 1.99004745483398 * c - 0.99007225036621 * d; out[i] += (u - 2 * c + d) * (u - 2 * c + d); d = c; c = u; }
}
double level_loud(const float *l, const float *r, size_t n) {
    if (!n) return -100;
    double *p = calloc(n, sizeof *p); if (!p) return NAN;
    weigh(l, n, p); weigh(r, n, p);
    size_t many = n < 19200 ? 1 : (n - 19200) / 4800 + 1, each = n < 19200 ? n : 19200; double *m = calloc(many, sizeof *m); if (!m) { free(p); return NAN; }
    for (size_t k = 0; k < many; k++) { for (size_t i = 0; i < each; i++) m[k] += p[k * 4800 + i]; m[k] /= (double)each; }
    double least = 1.1724653e-7, mean = 0;
    for (int turn = 0; turn < 2; turn++) { double sum = 0; size_t some = 0; for (size_t k = 0; k < many; k++) if (m[k] > least) { sum += m[k]; some++; } mean = some ? sum / (double)some : 0; if (!some) break; least = fmax(0.1 * mean, 1.1724654e-7); }
    free(p); free(m); return mean > 0 ? -0.691 + 10 * log10(mean) : -100;
}

static double within(double x, double low, double high) { return x >= low ? fmin(x, high) : low; }
int level_behind(uint64_t chain, double front, Level want, const float *x, size_t n, const _Atomic uint32_t *ask, uint32_t mine, double *behind) {
    if (!chain || n < 24000 || n > 60 * 48000 || !(front > 0 && front < 1000)) return 0;
    n = n / CELL * CELL; float *d = malloc(3 * n * sizeof *d); if (!d) return 0;
    float *l = d + n, *r = l + n; int good = 1;
    for (size_t i = 0; i < n; i++) d[i] = fabsf(x[i]) < 100 ? (float)(x[i] * front) : 0;
    for (size_t i = 0; good && i < n; i += CELL) good = (i % 4800 || !ask || atomic_load_explicit(ask, memory_order_relaxed) == mine) && voice_play(chain, d + i, CELL, l + i, CELL, r + i, CELL);
    // A chain that gives what is no number is broken, not quiet.
    for (size_t i = 0; good && i < n; i++) good = isfinite(l[i]) && isfinite(r[i]);
    if (good) {
        double bare = level_loud(d, d, n), loud = level_loud(l, r, n);
        good = bare > -70 && isfinite(loud) && (!ask || atomic_load(ask) == mine);
        // A chain that lets nothing of this through (a gate) must not be turned all the way up.
        if (good) *behind = loud > -70 ? within(pow(10, (bare + want.plus - loud) / 20), want.least, want.most) : 0.5;
    }
    free(d); return good;
}

void level_made_up(float *x) {
    static const double hz[6] = { 82.4, 123.5, 164.8, 207.7, 246.9, 329.6 }; float top = 0;
    for (int i = 0; i < LEVEL_MADE_UP; i++) { double t = fmod(i / 48000.0, 0.75), y = 0; for (int s = 0; s < 6; s++) for (int h = 1; h < 9; h++) y += sin(2 * M_PI * h * hz[s] * (t - 0.004 * s) + s) / h * exp(-(1.2 + 0.5 * h) * t); x[i] = (float)(y * fmin(1, t / 0.003) * fmin(1, (0.75 - t) / 0.01)); top = fmaxf(top, fabsf(x[i])); }
    for (int i = 0; i < LEVEL_MADE_UP; i++) x[i] *= 0.2512f / top;
}
