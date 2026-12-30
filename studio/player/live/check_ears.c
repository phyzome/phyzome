// What reaches the ears when nothing stands in the live path: no voice chain and no amp, only oneself and the song. Whatever the window does and
// whatever comes in, oneself begins at -20 dB over half a second, stays under -9, and all together under -6; and what howls is switched off.
//   check_ears     on the card of memory; opens no device and plays nothing
#include "card.c"
#include "studio.c"
_Bool voice_free(uint64_t h) { (void)h; return 1; }
_Bool voice_play(uint64_t h, const float *x, size_t n, float *l, size_t ln, float *r, size_t rn) { (void)h; (void)x; (void)n; (void)l; (void)ln; (void)r; (void)rn; return 0; }
static int fine, bad;
#define OK(good, ...) do { if (good) { fine++; printf("  ok   "); } else { bad++; printf("  FAIL "); } printf(__VA_ARGS__); puts(""); fflush(stdout); } while (0)
static double dB(double x) { return 20 * log10(x + 1e-15); }
static uint32_t seed = 7; static double chance(void) { seed = seed * 1664525u + 1013904223u; return (seed >> 8) / 16777216.0; }
static int song; static uint64_t songs;   // 0 nothing, 1 full scale, 2 far over it, 3 no numbers
static void fill(uint64_t s, uint64_t d, float *o, size_t n) { (void)s; (void)d; for (size_t i = 0; i < n; i++, songs++) { float v = (float)sin((double)(songs / 2) * 0.031); o[i] = song == 0 ? 0 : song == 1 ? v : song == 2 ? 40 * v : songs % 97 == 0 ? NAN : songs % 89 == 0 ? INFINITY : 3 * v; } }
static double look[36]; static uint64_t h; static double rate; static uint32_t block; static double t;
static int start(int guitar) { t = 0; int good = pz_input_start_memory(h, rate, 2, 0, block, 0.01, (uint32_t)guitar, fill, 0, 0, NULL, 0) != 0; pz_input_way(h, 2); return good; }
// Sings `amp` for so long and says how loud it was at the most, between `from` and the end.
static double sings(double secs, double amp, double from) {
    static float x[2 * 4096], y[2 * 4096]; double most = 0; for (double at = 0; at < secs; at += block / rate) {
        for (uint32_t i = 0; i < block; i++, t += 1 / rate) { x[2 * i] = (float)(amp * sin(2 * M_PI * 331 * t)); x[2 * i + 1] = 9; }   // the other input is loud and must never be heard
        if (!pz_input_turn(h, x, 2 * block, y, 2 * block, 0)) return -1;
        for (uint32_t i = 0; i < 2 * block; i++) { if (!(fabsf(y[i]) < 1e9f)) return 1e9; if (at >= from) most = fmax(most, fabs(y[i])); } }
    return most;
}
// Hears itself: after 20 ms, a quarter of a second and two, with a voice of full scale. It is right if it comes in slowly and is at -20 then.
static int low(char *say, size_t n) { double a = sings(0.02, 1, 0), b = sings(0.23, 1, 0), c = sings(1.75, 1, 1); snprintf(say, n, "%.0f, %.0f, %.1f dB after 20 ms, 0.25 and 2 s", dB(a), dB(b), dB(c)); return a >= 0 && a < 0.012 && b < 0.075 && fabs(dB(c) + 20) < 0.5; }
int main(void) {
    static const double R[4] = { 44100, 48000, 96000, 192000 }; static const uint32_t B[4] = { 128, 64, 512, 1024 }; char s[200];
    h = pz_input_new();
    for (int k = 0; k < 4; k++) { rate = R[k]; block = B[k]; song = 0; printf("%.0f Hz, blocks of %u\n", rate, block);
        OK(start(0) && sings(1, 1, 0) == 0, "started and allowed through PHYZOME, but not asked for: not a bit of it is heard");
        pz_input_listen(h, 1); OK(low(s, sizeof s), "asked for: %s", s);
        pz_input_level(h, 12); double top = sings(3, 1, 0); OK(top > 0.3 && top <= 0.355 * 1.0001, "the slider at the top and a voice of full scale: %.2f dB, the ceiling is -9", dB(top));
        pz_input_listen(h, 0); sings(0.6, 1, 0); pz_input_listen(h, 1); OK(low(s, sizeof s), "off and on again: %s", s);
        pz_input_level(h, 12); sings(2, 1, 0); pz_input_way(h, 1); sings(0.3, 1, 0); OK(sings(1, 1, 0) == 0, "through the card instead: silent to the bit"); pz_input_way(h, 2); OK(sings(1, 1, 0) == 0, "back again: still off"); pz_input_listen(h, 1); OK(low(s, sizeof s), "and asked for: %s", s);
        pz_input_level(h, 12); sings(2, 1, 0); pz_input_listen(h, 1); OK(sings(0.5, 1, 0) <= 0.355 * 1.0001 && fabs(dB(sings(0.5, 1, 0)) + 20) < 0.5, "asked for once more while it is on: down to -20");
        pz_input_level(h, 12); sings(2, 1, 0); pz_input_pull(h); sings(0.05, 1, 0); OK(sings(1, 1, 0) == 0, "the plug is pulled: silent"); pz_input_look(h, look, 36); OK(look[1] == 1, "and the window is told");
        pz_input_stop(h); OK(start(0) && sings(1, 1, 0) == 0, "another card: off"); pz_input_listen(h, 1); OK(low(s, sizeof s), "and asked for: %s", s);
        double worst = 0; int none = 0; for (song = 1; song < 4; song++) { pz_input_song(h, song == 1 ? 1 : 50); pz_input_level(h, song == 3 ? NAN : 99); double m = sings(2, song == 2 ? 30 : 1, 0); worst = fmax(worst, m); if (m < 0.1) none++; } OK(worst <= 0.5 * 1.0001 && !none, "a loud song, one far over full scale and one full of no numbers, with the voice: %.2f dB at the most, the ceiling is -6", dB(worst));
        pz_input_stop(h); }
    // Every hand of the window in any order.
    rate = 48000; block = 64; song = 1; start(0); double most = 0, own = 0; int wrong = 0; for (int i = 0; i < 6000; i++) { int what = (int)(chance() * 9); if (what == 0) pz_input_listen(h, chance() < 0.7); if (what == 1) pz_input_level(h, 60 * chance() - 45); if (what == 2) pz_input_way(h, chance() < 0.7 ? 2 : (uint32_t)(3 * chance())); if (what == 3) pz_input_song_does(h, (uint32_t)(4 * chance()), chance() < 0.5, chance() < 0.5); if (what == 4) pz_input_test(h);
        if (what == 5 && chance() < 0.05) { pz_input_pull(h); sings(0.05, 1, 0); pz_input_stop(h); start(chance() < 0.5); } if (what == 6) song = chance() < 0.5; if (what == 7) pz_input_song(h, 2 * chance()); double m = sings(0.03 * chance(), 4 * chance(), 0); if (m < 0 || m > 1e8) wrong++; most = fmax(most, m); if (!song) own = fmax(own, m); }
    OK(!wrong && most <= 0.5 * 1.0001, "6,000 things in any order, a voice up to 12 dB over full scale: %.2f dB at the most", dB(most)); pz_input_stop(h); song = 0;
    // Headphones beside the microphone: what leaves comes in again 15 to 60 ms later, louder than it left.
    int missed = 0, tries = 0; double latest = 0, after = 0, loudest = 0; for (int g = 0; g < 2; g++) for (double way = 0.015; way < 0.061; way += 0.009) for (double back = 1.3; back < 9; back *= 2) { start(g); pz_input_listen(h, 1); pz_input_level(h, 6); tries++;
        static float ring[16384]; memset(ring, 0, sizeof ring); float x[128], y[128]; uint32_t p = 0, d = (uint32_t)(way * 48000); double found = -1; int blocks = (int)(12 * 48000 / 64); double end = 0; for (int i = 0; i < blocks; i++) { for (int j = 0; j < 64; j++) { x[2 * j] = (float)fmax(-1, fmin(1, back * ring[(p + (uint32_t)j - d) & 16383] + 0.002 * (chance() - 0.5))); x[2 * j + 1] = 0; } pz_input_turn(h, x, 128, y, 128, 0);
            for (int j = 0; j < 64; j++) { ring[(p + (uint32_t)j) & 16383] = y[2 * j]; loudest = fmax(loudest, fabs(y[2 * j])); if (found >= 0 && i * 64 / 48000.0 > found + 1) end = fmax(end, fabs(y[2 * j])); } p += 64; if (found < 0 && i % 38 == 0) { pz_input_look(h, look, 36); if (look[2] == 1) found = i * 64 / 48000.0; } }
        if (found < 0) missed++; else latest = fmax(latest, found); after = fmax(after, end); pz_input_stop(h); }
    OK(!missed && after == 0 && loudest <= 0.355 * 1.0001, "%d ways to howl, voice and guitar: %d missed, the latest switched off after %.1f s, silent then; never above %.1f dB", tries, missed, latest, dB(loudest));
    pz_input_free(h); printf("%s: %d ok, %d failed\n", bad ? "NOT GOOD" : "ALL GOOD", fine, bad); return bad != 0;
}
