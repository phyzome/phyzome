// One device open for hours: no gap and no click in the own voice. Made-up sound only; no device is opened.
// The places in the sound used to be added up step by step; after half an hour at 88.2 kHz, or four at 44.1, the rounding cost one frame.
#include "live.h"
#include <math.h>
#include <stdio.h>
uint32_t voice_fit(const float *x, size_t n, uint32_t w, double *o, size_t m) { (void)x; (void)n; (void)w; (void)o; (void)m; return 3; }
_Bool voice_free(uint64_t h) { (void)h; return 1; }
_Bool voice_play(uint64_t h, const float *x, size_t n, float *l, size_t ln, float *r, size_t rn) { (void)h; (void)ln; (void)rn; for (size_t i = 0; i < n; i++) l[i] = r[i] = x[i]; return 1; }
int main(void) {
    static const double tries[3][2] = { { 88200, 1 }, { 96000, 1 }, { 44100, 5 } }; int bad = 0;
    for (int t = 0; t < 3; t++) {
        const double rate = tries[t][0], w = 2 * M_PI * 441 / rate; Live *v = live_new(rate, rate, 64, 0); live_listen(v, 1); live_level(v, 0); float x[64], l[64], r[64]; double a = 0, b = 0, usual = 0, most = 0;
        const uint64_t per = (uint64_t)rate, all = (uint64_t)(tries[t][1] * 3600 * rate);
        for (uint64_t k = 0; k < all; k += 64) {
            for (int i = 0; i < 64; i++) x[i] = 0.3f * (float)sin(w * (double)((k + (uint64_t)i) % per));
            live_in(v, x, 64, 0); live_out(v, l, r, 64, 0);
            for (int i = 0; i < 64; i++) { double d = fabs(l[i] - 2 * b + a); a = b; b = l[i]; if (k > 2 * per && k < 10 * per) usual = fmax(usual, d); else if (k >= 10 * per) most = fmax(most, d); }
        }
        int good = atomic_load(&v->gaps) == 0 && usual > 0 && most < 4 * usual; bad += !good;
        printf("  %s %.0f hours at %.0f Hz: %u gaps, sharpest bend %.5f (%.5f in the first seconds)\n", good ? "ok  " : "FAIL", tries[t][1], rate, atomic_load(&v->gaps), most, usual); live_free(v);
    }
    printf("%s: %d ok, %d failed\n", bad ? "NOT GOOD" : "ALL GOOD", 3 - bad, bad); return bad != 0;
}
