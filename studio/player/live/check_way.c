// Off, through the card, through PHYZOME; "Test it"; oneself or the old take; and where the song is when somebody sings into it.
// With the card of memory and made-up chains; opens no device and plays nothing.   check_way
#include "card.c"
#include "studio.c"

static int fine, bad;
#define OK(good, ...) do { if (good) { fine++; printf("  ok   "); } else { bad++; printf("  FAIL "); } printf(__VA_ARGS__); puts(""); fflush(stdout); } while (0)

// ---- the made-up chain: 1 gives back what comes in, 2 the same with a room that rings on
static double ring; static int told_two, shakes; static int64_t told_at, row_was, rows, jumps, stood; static double off; static uint64_t chain_told;
_Bool voice_play(uint64_t h, const float *x, size_t n, float *l, size_t ln, float *r, size_t rn) {
    (void)ln; (void)rn;
    for (size_t i = 0; i < n; i++) { if (h == 2) { ring = 0.9995 * ring + 0.01 * x[i]; l[i] = r[i] = x[i] + (float)ring; } else l[i] = r[i] = x[i]; }
    if (h == 3 && told_at >= 0) { // Not where the made-up ramp itself jumps: there the converter rings.
        double is = x[0] * 96000; int64_t w = told_at % 48000; if (w > 500 && w < 47500 && llabs(told_at - 5000) > 500 && llabs(told_at - 7000) > 500 && llabs(told_at - 185000) > 500) { rows++; off = fmax(off, fabs(is - (double)(told_at % 48000))); } }
    return 1;
}
_Bool voice_free(uint64_t h) { (void)h; return 1; }
static _Bool at_(uint64_t h, int64_t frame) { if (h == 4) { told_two++; return 1; } chain_told = h; if (frame < 0) stood++; else if (told_at >= 0 && frame != told_at + 16) jumps++; row_was = told_at; told_at = frame; return 1; }

// ---- the made-up song: a tone, or nothing. It stands until 20,000 frames of what `fill` gave, then runs from 5,000, and jumps back at 200,000.
static uint64_t given; static double song_hz;
static void fill(uint64_t side, uint64_t desk, float *out, size_t n) { (void)side; (void)desk; for (size_t i = 0; i < n / 2; i++, given++) out[2 * i] = out[2 * i + 1] = 0.3f * (float)sin(2 * M_PI * song_hz * (double)given / 48000); }
static int64_t where(uint64_t side, uint64_t desk, int64_t s) { (void)side; (void)desk; return s < 20000 ? -1 : s < 200000 ? s - 20000 + 5000 : s - 200000 + 7000; }

// ---- the recorder: only what comes, as it is
static float *took_; static size_t took_n;
static void dry(uint64_t to, const float *x, size_t n, uint64_t frame, double song, double way) { (void)to; (void)frame; (void)song; (void)way; if (took_n + n <= 1 << 20) { memcpy(took_ + took_n, x, n * 4); took_n += n; } }

enum { B = 64 };
static double rate = 48000, sung_hz = 997; static uint64_t now_; static uint64_t h;
static float in[B], out[2 * B], *kept; static size_t kept_n;
static uint32_t stands = 0;    // what the song does when the input is opened
static void on(uint32_t kind) { if (!stands) pz_input_song_does(h, 0, 0, 0); given = 0; now_ = 0; took_n = kept_n = 0; ring = 0; pz_input_start_memory(h, rate, 1, 0, B, 0.006, kind, fill, 0, 7, dry, 0); }
// So many seconds with a tone at the microphone, or without; every frame that leaves is kept.
static void go(double s, float loud) { for (int k = (int)(s * rate / B); k > 0; k--) { for (int i = 0; i < B; i++, now_++) in[i] = loud * (float)sin(2 * M_PI * sung_hz * (double)now_ / rate); pz_input_turn(h, in, B, out, 2 * B, 0); if (kept_n + 2 * B <= 1 << 22) { memcpy(kept + kept_n, out, sizeof out); kept_n += 2 * B; } } }
// How loud the tone `hz` is in the last `s` seconds, against full scale.
static double tone(double hz, double s) { size_t n = (size_t)(s * rate), a = kept_n / 2 - n; double c = 0, d = 0; for (size_t i = 0; i < n; i++) { double w = 0.5 - 0.5 * cos(2 * M_PI * ((double)i + 0.5) / (double)n), p = 2 * M_PI * hz * (double)i / rate; c += w * kept[2 * (a + i)] * cos(p); d += w * kept[2 * (a + i)] * sin(p); } return 20 * log10(4 * sqrt(c * c + d * d) / (double)n + 1e-12); }
static double most(size_t from, size_t to) { double m = 0; for (size_t i = from; i < to; i++) m = fmax(m, fabs(kept[i])); return m; }
// The largest bend: a tone that is only turned up and down has none that is sharper than its own.
static double bend(size_t from, size_t to) { double m = 0; for (size_t i = from + 4; i < to; i += 2) m = fmax(m, fabs(kept[i] - 2 * kept[i - 2] + kept[i - 4])); return m; }

int main(void) {
    h = pz_input_new(); took_ = malloc(4 << 20); kept = malloc(16 << 20); double look[36]; song_hz = 500;
    // Every line of both tables.
    { int lines = 0, wrong = 0; double worst = -300, least = 0; for (uint32_t way = 0; way < 3; way++) for (uint32_t hear = 0; hear < 2; hear++) for (uint32_t does = 0; does < 4; does++) for (uint32_t take = 0; take < 2; take++) for (uint32_t muted = 0; muted < 2; muted++) {
        on(0); pz_input_chain(h, 2, 0); pz_input_way(h, way); pz_input_listen(h, hear); pz_input_level(h, 0); go(1, 0.2f); uint32_t old = pz_input_song_does(h, does, take, muted); go(1.2, 0.2f);
        int want_old = does == 3 && take && !muted, want = way == 2 && hear && !want_old; double is = tone(997, 0.5), song = tone(500, 0.5); lines++;
        if ((int)old != want_old || (want ? is < -20 : is > -90) || song < -20) { wrong++; printf("       way %u, hear %u, does %u, take %u, muted %u: %.1f dB, old take %u, song %.1f\n", way, hear, does, take, muted, is, old, song); }
        if (want) least = fmin(least, is); else worst = fmax(worst, is); pz_input_stop(h); }
      OK(!wrong, "all %d lines of both tables: oneself is heard at %.1f dB and more, or not at all (%.0f dB); the old take exactly where oneself gives way", lines, least, worst); }
    // Not a bit of it.
    { int same = 1, take = 1; float *a = malloc(16 << 20), *t = malloc(4 << 20); size_t tn = 0; for (uint32_t way = 0; way < 2; way++) for (uint32_t kind = 0; kind < 2; kind++) {
        size_t n = 0; for (int sings = 0; sings < 2; sings++) { on(kind); pz_input_chain(h, 2, 31); pz_input_way(h, way); pz_input_listen(h, 1); pz_input_level(h, 12); go(0.5, sings ? 0.9f : 0); for (uint32_t d = 0; d < 4; d++) { pz_input_song_does(h, d, d & 1, 0); go(0.3, sings ? 0.9f : 0); } pz_input_look(h, look, 36);
            if (look[16] != 0) same = 0; pz_input_stop(h); if (!sings) { memcpy(a, kept, kept_n * 4); n = kept_n; } else if (n != kept_n || memcmp(a, kept, n * 4)) same = 0; }
        if (!tn) { tn = took_n; memcpy(t, took_, tn * 4); } else if (tn != took_n || memcmp(t, took_, tn * 4)) take = 0; }
      on(0); pz_input_chain(h, 2, 31); pz_input_way(h, 2); pz_input_listen(h, 1); go(0.5, 0.9f); for (uint32_t d = 0; d < 4; d++) { pz_input_song_does(h, d, d & 1, 0); go(0.3, 0.9f); } pz_input_stop(h); if (tn != took_n || memcmp(t, took_, tn * 4)) take = 0;
      OK(same, "off and through the card, whoever sings and whatever is asked for: what leaves is the same to the bit as with nobody there"); OK(take && tn > 48000, "the take is the same to the bit with all three ways (%zu frames)", tn); free(a); free(t); }
    { int right = 1; on(0); pz_input_chain(h, 1, 0); pz_input_listen(h, 1); pz_input_level(h, 12); go(0.5, 0.5f); pz_input_look(h, look, 36); if (look[16] != 0 || tone(997, 0.3) > -90) right = 0; pz_input_way(h, 2); pz_input_listen(h, 1); go(0.5, 0.5f); pz_input_stop(h); on(0); pz_input_chain(h, 1, 0); pz_input_listen(h, 1); go(0.5, 0.5f); if (tone(997, 0.3) > -90) right = 0; pz_input_stop(h);
      OK(right, "after every start it is Off, also after one that ended through PHYZOME"); }
    { song_hz = 0; on(0); pz_input_chain(h, 2, 0); pz_input_way(h, 1); go(1, 0.9f); pz_input_way(h, 2); pz_input_listen(h, 1); size_t k = kept_n; go(0.5, 0); OK(most(k, kept_n) == 0, "what was sung through the card does not ring on in the chain when one goes over to PHYZOME"); pz_input_stop(h); song_hz = 500; }
    // Another choice while a tone sounds. The song is silent here, so that every bend is one's own.
    { int right = 1; double sharp = 0, first = 0; for (int p = 0; p < 2; p++) { rate = p ? 44100 : 48000; song_hz = 0; on(0); pz_input_chain(h, 1, 0); pz_input_way(h, 2); pz_input_listen(h, 1); pz_input_level(h, 0); go(1.5, 0.3f); size_t was = kept_n; double own = bend(was - 20000, was);
        for (uint32_t way = 0; way < 2; way++) { pz_input_way(h, way); go(0.4, 0.3f); size_t gone = kept_n; go(0.2, 0.3f); if (most(gone, kept_n) != 0) right = 0; pz_input_way(h, 2); go(0.3, 0.3f); if (most(gone, kept_n) != 0) right = 0; size_t k = kept_n; pz_input_listen(h, 1); go(0.02, 0.3f); first = fmax(first, most(k, kept_n)); go(1, 0.3f); double soft = most(kept_n - 4000, kept_n); if (soft > 0.0301 || soft < 0.025) right = 0; pz_input_level(h, 0); go(1.2, 0.3f); }
        sharp = fmax(sharp, bend(was - 20000, kept_n) / own); pz_input_stop(h); } rate = 48000;
      OK(right && sharp < 1.2 && first < 0.01, "another choice in the middle of a tone: no crack (sharpest bend %.3f of the tone's own), silent to the bit after 0.4 s, and it begins again at -20 dB, softly (%.4f after 20 ms)", sharp, first); }
    // Oneself and the old take.
    { int right = 1; on(0); pz_input_chain(h, 1, 0); pz_input_way(h, 2); pz_input_listen(h, 1); pz_input_level(h, -6); go(1.5, 0.3f); double before_ = most(kept_n - 4000, kept_n), own = bend(kept_n - 20000, kept_n); size_t a = kept_n;
      if (pz_input_song_does(h, 3, 1, 0) != 1) right = 0; go(0.4, 0.3f); size_t b = kept_n; go(0.4, 0.3f); if (pz_input_song_does(h, 3, 0, 0) != 1 || pz_input_song_does(h, 3, 1, 1) != 1) right = 0; pz_input_level(h, 12); go(0.4, 0.3f); pz_input_level(h, -6); go(0.2, 0.3f); if (most(b, kept_n) != 0) right = 0;
      pz_input_look(h, look, 36); if (look[16] != 1 || look[17] != -6) right = 0; size_t c = kept_n; if (pz_input_song_does(h, 0, 1, 0) != 0) right = 0; go(0.02, 0.3f); double soon = most(c, kept_n); go(1.2, 0.3f); double after = most(kept_n - 4000, kept_n);
      if (pz_input_song_does(h, 3, 0, 0) != 0 || pz_input_song_does(h, 3, 1, 0) != 0) right = 0; go(0.5, 0.3f); if (most(kept_n - 4000, kept_n) < 0.9 * after) right = 0;
      OK(right && fabs(after - before_) < 1e-3 && soon < 0.1 * after && bend(a, kept_n) < 1.2 * own, "an old take plays: oneself is silent to the bit, also when the slider is moved or the row is muted in the middle; afterwards back over half a second, as loud as before (%.3f, %.3f)", before_, after); pz_input_stop(h); }
    { int right = 1; song_hz = 0; pz_input_song_does(h, 0, 0, 0); if (pz_input_song_does(h, 3, 1, 0) != 1) right = 0; stands = 3; on(0); stands = 0; pz_input_chain(h, 1, 0); pz_input_way(h, 2); pz_input_listen(h, 1); go(1, 0.3f); if (most(0, kept_n) != 0) right = 0; if (pz_input_song_does(h, 0, 1, 0)) right = 0; go(1, 0.3f); if (most(kept_n - 4000, kept_n) < 0.02) right = 0; pz_input_stop(h);
      OK(right, "the input is opened while an old take plays: oneself is silent until the song stands"); }
    // "Test it" while the question whether it howls has the voice down: that must not open it.
    { double open = 0, shut_ = 0; int asked_ = 0, deaf = 0; for (int p = 0; p < 60; p++) { on(0); pz_input_chain(h, 1, 0); pz_input_way(h, 2); pz_input_listen(h, 1); pz_input_level(h, 12); int k = 0; for (; k < 6000; k++) { go(1.01 * B / rate, 0.9f); if (IN->card.live->duck < 0.02f && IN->card.live->mute > 1) break; } if (k < 6000) asked_++; go((1.01 + p) * B / rate, 0.9f); double d = IN->card.live->duck; if (d > 0.02) { pz_input_stop(h); continue; }
        size_t a = kept_n; pz_input_test(h); go(0.03, 0.9f); open = fmax(open, most(a, kept_n)); a = kept_n; go(2.5, 0.9f); if (IN->card.live->wait || IN->card.live->have) deaf = 1; shut_ = fmax(shut_, most(a, kept_n)); pz_input_stop(h); }
      OK(asked_ > 30 && open < 0.01 && shut_ == 0 && !deaf, "Test it while the voice is held down by the question whether it howls: it stays down, and the question is as awake afterwards as at first (%.4f, %.4f; %d times)", open, shut_, asked_); }
    // A take begins inside a test.
    { int right = 1; song_hz = 500; for (uint32_t d = 1; d < 3; d++) for (int soon = 0; soon < 2; soon++) { on(0); pz_input_song_does(h, 0, 0, 0); go(1, 0); pz_input_test(h); pz_input_look(h, look, 36); if (look[19] != 3) right = 0; if (!soon) go(0.05, 0); size_t a = kept_n; pz_input_song_does(h, d, 0, 0); go(0.7, 0); if (!soon) { double early = most(a + (size_t)(0.022 * rate), a + (size_t)(0.03 * rate)); if (early < 0.12) right = 0; } if (most(kept_n - 4000, kept_n) < 0.14) right = 0; pz_input_song_does(h, 0, 0, 0); if (pz_input_test(h) != 1) right = 0; go(1, 0); if (most(kept_n - 4000, kept_n) != 0) right = 0; pz_input_stop(h); }
      OK(right, "a count-in or a take ends the test, and the song is back for the first click; afterwards one can test again"); }
    // The click or the music of a program that plays them itself, without a song: also silent in a test.
    { static float same[480000]; for (int i = 0; i < 480000; i++) same[i] = 0.2f; Sound click = { same, same, 480000 }; double was = song_hz; song_hz = 0; on(0); Live *v = IN->card.live; v->fill = NULL; v->beat_sound = &click; live_go(v); go(1, 0); double before = most(kept_n - 4000, kept_n); pz_input_test(h); go(1, 0); double in_it = most(kept_n - 4000, kept_n); live_test_ends(v); go(0.1, 0); double after = most(kept_n - 2000, kept_n); pz_input_stop(h); song_hz = was;
      OK(before > 0.1 && in_it == 0 && after > 0.9 * before, "a click that no song plays: silent in a test too, and back at once (%.3f, %.3f, %.3f)", before, in_it, after); }
    // "Test it".
    { int right = 1; double t[3] = { 0 }; for (int p = 0; p < 2; p++) { rate = p ? 44100 : 48000; song_hz = 500; if (pz_input_test(h)) right = 0; on(0); pz_input_chain(h, 2, 0); pz_input_way(h, 2); pz_input_listen(h, 1); pz_input_level(h, 0); go(2, 0.3f); double own = bend(kept_n - 20000, kept_n), was = most(kept_n - 20000, kept_n); size_t a = kept_n; uint64_t g = given;
        if (pz_input_test(h) != 1) right = 0; go(1, 0.3f); pz_input_look(h, look, 36); if (!(look[19] > 1.9 && look[19] < 2.1)) right = 0; go(4, 0.3f); size_t first = a, last = 0, run = 0; for (size_t i = a; i < kept_n; i++) { run = kept[i] == 0 ? run + 1 : 0; if (run > last) { last = run; first = i + 1; } }
        t[0] = (double)last / 2 / rate; t[1] = most(first, first + (size_t)(0.02 * rate) * 2); t[2] = most(kept_n - 20000, kept_n); if (t[0] < 3 || t[0] > 3.02 || (first - last - a) / 2 > 0.02 * rate || t[1] > 0.05 || fabs(t[2] - was) > 0.02 * was || bend(a, kept_n) > 1.2 * own) right = 0;
        if (fabs((double)(given - g) - (double)(kept_n - a) / 2 * 48000 / rate) > 3) right = 0; pz_input_look(h, look, 36); if (look[2] != 0 || look[16] != 1 || look[19] != 0) right = 0;
        size_t late = took_n; pz_input_song_does(h, 1, 0, 0); if (pz_input_test(h)) right = 0; pz_input_song_does(h, 2, 0, 0); if (pz_input_test(h)) right = 0; if (took_n != late) right = 0; pz_input_stop(h); } rate = 48000;
      OK(right, "Test it: silent within 20 ms, %.3f s to the bit, song and oneself, then softly back (%.3f after 20 ms) to %.3f; the song has gone on; not while a take is counted in or recorded", t[0], t[1], t[2]); }
    // Where the song is.
    static const double R[3] = { 48000, 44100, 96000 }; for (int p = 0; p < 3; p++) { rate = R[p]; song_hz = 0; told_at = -1; rows = jumps = stood = 0; off = 0; pz_input_place(h, where, at_); on(0); pz_input_way(h, 2); pz_input_listen(h, 1); pz_input_chain(h, 3, 0);
        for (int k = 0; k < (int)(6 * rate / B); k++) { for (int i = 0; i < B; i++, now_++) { double s = (double)now_ * 48000 / rate - 0.006 * 48000; int64_t f = where(0, 0, llround(s)); in[i] = f < 0 ? 0 : (float)((double)(f % 48000) / 96000); }
            // The card's word on its own delay trembles by a few frames.
            IN->card.memory_way = 0.006 + 0.0001 * (k % 3 - 1); pz_input_turn(h, in, B, out, 2 * B, 0); }
        double far = off; told_two = 0; pz_input_chain(h, 4, 0); for (int k = 0; k < 40; k++) pz_input_turn(h, in, B, out, 2 * B, 0); int64_t now_at = told_at; pz_input_turn(h, in, B, out, 2 * B, 0); shakes = told_two > 50 && told_at > now_at; off = far;
        OK(rows > 10000 && off <= 16 && jumps <= 2 && stood > 1000 && chain_told == 3 && shakes, "%.0f Hz: each row is told the frame of the song it was sung to, at most %.1f frames beside it over %lld rows; %lld jumps for the song's one, though the card's times tremble; with two chains both are told", rate, off, (long long)rows, (long long)jumps); pz_input_stop(h); }
    rate = 48000; pz_input_place(h, NULL, NULL); stood = rows = 0; told_at = -1; on(0); pz_input_way(h, 2); pz_input_chain(h, 3, 0); go(0.2, 0.3f); OK(!stood && !rows, "nobody to ask: no chain is told anything"); pz_input_stop(h);
    // The plain sound as late as the chain: Drive and Heavy together are 93 frames.
    { float *a = malloc(1 << 20); int same = 1; song_hz = 0; for (int i = 0; i < 3; i++) { uint32_t late = (uint32_t[]){ 0, 93, 240 }[i]; on(0); IN->card.live->amount = 0; IN->card.live->amount_at = 0; pz_input_way(h, 2); pz_input_listen(h, 1); if (!pz_input_chain(h, 1, late)) same = 0; go(1, 0.3f); if (!i) memcpy(a, kept, 1 << 18); pz_input_stop(h);
        // The levels move alike in both, so late in the run, where they rest, one is the other so much later.
        if (i) for (size_t k = 40000; k < 45000; k++) if (fabsf(kept[2 * k] - a[2 * (k - late)]) > 1e-5f && 2 * k < 1 << 16) same = 0; if (i) { double d = 0; for (size_t k = 30000; k < 32000; k++) d = fmax(d, fabs(kept[2 * k] - 0.03 * sin(2 * M_PI * 997 * ((double)k - late) / 48000) * 1.0)); if (d > 0.031) same = 0; } }
      on(0); if (pz_input_chain(h, 1, 241)) same = 0; pz_input_stop(h); OK(same, "a chain up to 240 frames late has its plain sound beside it; a later one is refused"); free(a); }
    pz_input_free(h); printf("%s: %d ok, %d failed\n", bad ? "NOT GOOD" : "ALL GOOD", fine, bad); return bad != 0;
}
