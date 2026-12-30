// The song over a loudspeaker: whatever is asked for, in whatever order, not a bit of the input leaves. Every run is made twice, once with a loud input
// and once with a silent one, and what goes out has to be the same to the bit. Made-up sound, cards of memory; opens no device and plays nothing.
#include "card.c"
#include "studio.c"

static int fine, bad;
#define OK(good, ...) do { if (good) { fine++; printf("  ok   "); } else { bad++; printf("  FAIL "); } printf(__VA_ARGS__); puts(""); fflush(stdout); } while (0)

// ---- made-up chains: 1 gives back what comes in, 2 with a room that rings on, 3 hisses by itself, 4 is far too loud, 5 gives what is no number
static double room; static uint32_t own; static float given_chain;    // the loudest a chain was given
_Bool voice_play(uint64_t h, const float *x, size_t n, float *l, size_t ln, float *r, size_t rn) {
    (void)ln; (void)rn; for (size_t i = 0; i < n; i++) { given_chain = fmaxf(given_chain, fabsf(x[i])); room = 0.9995 * room + 0.01 * x[i]; own = own * 1664525u + 1013904223u; l[i] = r[i] = h == 2 ? x[i] + (float)room : h == 3 ? x[i] + (float)((int32_t)own / 4e9) : h == 4 ? 1000 * x[i] : h == 5 && i == 3 ? NAN : x[i]; } return 1; }
_Bool voice_free(uint64_t h) { (void)h; return 1; }
static _Bool knob(uint64_t c, uint32_t k, float v) { (void)c; (void)k; (void)v; return 1; }
static _Bool after(uint64_t c, uint64_t b) { (void)c; (void)b; return 1; }
static _Bool at_(uint64_t c, int64_t f) { (void)c; (void)f; return 1; }
static int64_t where(uint64_t s, uint64_t d, int64_t f) { (void)s; (void)d; return f; }

static uint64_t given; static void fill(uint64_t side, uint64_t desk, float *out, size_t n) { (void)side; (void)desk; for (size_t i = 0; i < n / 2; i++, given++) { out[2 * i] = 0.3f * sinf((float)(given % 48000) * 0.03f); out[2 * i + 1] = 0.2f * sinf((float)(given % 48000) * 0.05f); } }
// The recorder: a sum over all it gets, so that two takes can be compared, and the loudest.
typedef struct Rec { uint64_t sum, n; float most; } Rec;
static void add(Rec *r, const void *p, size_t n) { const uint8_t *b = p; for (size_t i = 0; i < n; i++) r->sum = (r->sum ^ b[i]) * 1099511628211ull; }
static void dry(uint64_t to, const float *x, size_t n, uint64_t frame, double song, double way) { Rec *r = (Rec *)(uintptr_t)to; add(r, x, n * 4); add(r, &frame, 8); add(r, &song, 8); add(r, &way, 8); r->n += n; for (size_t i = 0; i < n; i++) r->most = fmaxf(r->most, fabsf(x[i])); }

enum { B = 64 };
typedef struct Run { uint64_t h; int two, loud, planted; uint32_t kind, left; double at; uint64_t t; Rec take, out; float top; uint32_t dice; } Run;
#define RI (r->two ? 44100.0 : 48000.0)
// A plain start is with headphones; `loud` with a loudspeaker. `planted`: as if the start forgot to tell the live part. The check has to find that.
static uint32_t start(Run *r) {
    pz_input_place(r->h, where, at_); pz_input_follow(r->h, after); pz_input_turns(r->h, knob);
    const uint64_t to = (uint64_t)(uintptr_t)&r->take; uint32_t yes;
    if (r->two) yes = (r->loud ? pz_input_start_memory_two_speakers : pz_input_start_memory_two)(r->h, 44100, 48000, 1, 0, B, B, 0.002, 0.004, r->kind, fill, 0, 0, dry, to);
    else yes = (r->loud ? pz_input_start_memory_speakers : pz_input_start_memory)(r->h, 48000, 1, 0, B, 0.006, r->kind, fill, 0, 0, dry, to);
    if (yes && r->planted) ((Input *)(uintptr_t)r->h)->card.live->never = 0;
    return yes;
}
static void plays(Run *r, int blocks, int sings) {
    float x[B], y[2 * B];
    for (int b = 0; b < blocks; b++, r->t++) {
        for (int i = 0; i < B; i++) { r->dice = r->dice * 1664525u + 1013904223u; x[i] = sings ? 0.8f * (float)((int32_t)r->dice / 2147483648.0) : 0; }
        memset(y, 0, sizeof y);
        if (r->two) { r->at += B / RI; pz_input_turn_in(r->h, x, B, r->left, r->at); r->left = 0; while (r->out.n * B / 48000.0 + 100 < r->at) { pz_input_turn_out(r->h, y, 2 * B, 0, 100 + r->out.n * B / 48000.0 + 0.003); goto heard_; back:; } continue; }
        pz_input_turn(r->h, x, B, y, 2 * B, r->left); r->left = 0; goto heard_;
    heard_:
        r->out.n++; add(&r->out, y, sizeof y); for (int i = 0; i < 2 * B; i++) r->top = fmaxf(r->top, fabsf(y[i])); if (r->two) goto back;
    }
}
enum { CALLS = 12 };
static const char *names[CALLS] = { "way 2", "listen", "level", "test", "chain", "the old take is over", "way 1", "again start", "stop and start", "live_way", "live_listen", "live_test" };
static void call(Run *r, int k, uint32_t q) {
    const uint64_t h = r->h; Live *l = ((Input *)(uintptr_t)h)->card.live;
    switch (k) {
        case 0: pz_input_way(h, 2); break;                 case 1: pz_input_listen(h, 1); break;
        case 2: pz_input_level(h, 12); break;              case 3: pz_input_test(h); break;
        case 4: pz_input_chain(h, 1 + q % 5, q % 200); pz_input_chain_turn(h, 1 + q % 5, 0, 1); break;
        case 5: pz_input_song_does(h, 3, 1, 0); pz_input_song_does(h, 0, 0, 0); break;
        case 6: pz_input_way(h, 1); break;                 case 7: start(r); break;
        case 8: pz_input_stop(h); start(r); break;         case 9: live_way(l, 2); break;
        case 10: live_listen(l, 1); break;                 case 11: live_test(l); break;
    }
}
static Run fresh(int two, int loud, int planted) { Run r = { .h = pz_input_new(), .two = two, .loud = loud, .planted = planted, .at = 100, .dice = 7 }; given = 0; room = 0; own = 1; return r; }
static void ends(Run *r) { pz_input_free(r->h); }

int main(void) {
    uint8_t why[200];
#define WHY(h) (memset(why, 0, 200), pz_input_why(h, why, 199), (char *)why)
    for (int two = 0; two < 2; two++) {
        printf("%s\n", two ? "TWO DEVICES" : "ONE DEVICE");
        // Four calls in every order, each as often as one likes, and a little sound after each.
        for (int planted = 0; planted < 2; planted++) {
            long orders = 0, leaks = 0; char first[120] = ""; const int all = CALLS * CALLS * CALLS * CALLS;
            for (int o = 0; o < all; o += planted ? 7 : 1) {
                uint64_t sum[2]; int no = 0;
                for (int sings = 0; sings < 2; sings++) { Run r = fresh(two, 1, planted); if (!start(&r)) no = 1; plays(&r, 3, sings); for (int k = 0, p = o; k < 4; k++, p /= CALLS) { call(&r, p % CALLS, (uint32_t)(o * 31 + k)); plays(&r, 3, sings); } plays(&r, 6, sings); if (!(r.top > 0)) no = 1; sum[sings] = r.out.sum; ends(&r); }
                orders++; if (no || sum[0] != sum[1]) { if (!leaks++) snprintf(first, sizeof first, "%s, %s, %s, %s", names[o % CALLS], names[o / CALLS % CALLS], names[o / CALLS / CALLS % CALLS], names[o / CALLS / CALLS / CALLS]); }
            }
            if (planted) OK(leaks > 100, "planted, a start that forgets it is a loudspeaker: found in %ld of %ld orders, first in \"%s\"", leaks, orders, first);
            else OK(leaks == 0 && orders == all, "%ld orders of four calls out of %d: the song plays, and what goes out is the same to the bit with a loud input and with a silent one%s%s", orders, CALLS, leaks ? "; NOT in " : "", first);
        }
        // A minute of any hand, ten times: long enough for all that comes up slowly, and for a test to run out.
        { int same = 1, off = 1; double top_ = 0; for (int run = 0; run < 10; run++) { uint64_t sum[2]; for (int sings = 0; sings < 2; sings++) { Run r = fresh(two, 1, 0); r.kind = run % 2; start(&r); uint32_t q = 99 + (uint32_t)run; for (int t = 0; t < 45000; t += 20) { q = q * 1664525u + 1013904223u; if ((q >> 8) % 8 == 0) call(&r, (int)((q >> 12) % CALLS), q >> 16); if ((q >> 8) % 128 == 3) r.left = B; if ((q >> 8) % 512 == 5) { pz_input_pull(r.h); plays(&r, 20, sings); pz_input_stop(r.h); start(&r); } plays(&r, 20, sings); double v[36]; pz_input_look(r.h, v, 36); if (v[16] != 0 || v[19] != 0 || !pz_input_speakers(r.h)) off = 0; } sum[sings] = r.out.sum; top_ = fmax(top_, r.top); ends(&r); } if (sum[0] != sum[1]) same = 0; }
          OK(same && off && top_ > 0.1, "ten minutes of any hand, voice and guitar, with blocks left out and the plug pulled: the same to the bit, and hearing oneself and the test are off at each look; the song at most %.2f", top_); }
        { Run r = fresh(two, 1, 0); start(&r); WHY(r.h); int quiet = !why[0]; pz_input_way(r.h, 2); int a = strstr(WHY(r.h), "loudspeaker") != NULL; ((Input *)(uintptr_t)r.h)->card.why[0] = 0; pz_input_listen(r.h, 1); int b = strstr(WHY(r.h), "loudspeaker") != NULL; ((Input *)(uintptr_t)r.h)->card.why[0] = 0; uint32_t t = pz_input_test(r.h); int c = strstr(WHY(r.h), "loudspeaker") != NULL;
          OK(quiet && a && b && !t && c && pz_input_speakers(r.h) == 1, "each of the three says so: %s", (char *)why); ends(&r); }
        // The two locks inside, each by itself: as if the ones before them had let somebody through.
        { Run r = fresh(two, 1, 0); r.kind = 1; start(&r); Live *l = ((Input *)(uintptr_t)r.h)->card.live; pz_input_chain(r.h, 2, 0); plays(&r, 400, 1); int still = 1; for (int t = 0; t < 400; t++) { atomic_store(&l->hears, WAY_HERE); atomic_store(&l->listen, 1); plays(&r, 1, 1); if (l->listen_at != 0) still = 0; } OK(still, "written past all calls that one hears oneself: it does not even begin to come up");
          given_chain = 0; for (int t = 0; t < 400; t++) { atomic_store(&l->hears, WAY_HERE); atomic_store(&l->listen, 1); l->listen_at = 1; plays(&r, 1, 1); } OK(given_chain == 0, "and written that it is up already: the chain gets zeros all the same (%.3f)", given_chain); ends(&r); }
        // The take, and headphones again.
        { Rec takes[2]; for (int loud = 0; loud < 2; loud++) { Run r = fresh(two, loud, 0); start(&r); plays(&r, 4000, 1); takes[loud] = r.take; ends(&r); }
          OK(takes[0].n > 200000 && takes[0].most > 0.7f && takes[0].n == takes[1].n && takes[0].sum == takes[1].sum, "the take over a loudspeaker is dry, and it and its place in the song are the same to the bit as with headphones (%llu frames)", (unsigned long long)takes[1].n); }
        { uint64_t sum[3]; double ear[3]; int right = 1; for (int k = 0; k < 3; k++) { Run r = fresh(two, k == 1, 0); if (k == 2) { r.loud = 1; start(&r); pz_input_way(r.h, 2); pz_input_listen(r.h, 1); plays(&r, 500, 1); pz_input_stop(r.h); const uint64_t h = r.h; r = fresh(two, 0, 0); pz_input_free(r.h); r.h = h; if (pz_input_speakers(h)) right = 0; }
            start(&r); if (pz_input_speakers(r.h) != (k == 1)) right = 0; pz_input_way(r.h, 2); pz_input_listen(r.h, 1); plays(&r, 2000, 1); double v[36]; pz_input_look(r.h, v, 36); ear[k] = v[16]; sum[k] = r.out.sum; ends(&r); }
          OK(right && ear[0] == 1 && ear[1] == 0 && ear[2] == 1 && sum[0] == sum[2] && sum[0] != sum[1], "stopped and opened again with headphones: all is as if there had never been a loudspeaker, to the bit"); }
    }
    printf("%s: %d ok, %d failed\n", bad ? "NOT GOOD" : "ALL GOOD", fine, bad); return bad != 0;
}
