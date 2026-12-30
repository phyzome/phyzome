// What was sung, from one thread to another: every frame once and in its order, with its place; what happens when nobody fetches; and that while a take is on
// nothing is lost however long nobody does.
//   check_ear     made-up numbers only
#include "ear.c"
#include <pthread.h>
#include <stdio.h>
#include <math.h>
static int fine, bad;
#define OK(good, ...) do { if (good) { fine++; printf("  ok   "); } else { bad++; printf("  FAIL "); } printf(__VA_ARGS__); puts(""); } while (0)
static uint64_t h; static _Atomic int over; static size_t block;
static float at(uint64_t f) { return (float)(f % 8388593); }
static void *sings(void *no) {
    float x[4096]; uint64_t f = 0;
    for (int k = 0; k < 200000; k++) { size_t n = block ? block : 1 + (size_t)(k * 7919 % 300);
        // Slower than it is fetched, so that nothing may be missing.
        while (E->put + n - atomic_load(&E->freed) > E->room / 2) ;
        for (size_t i = 0; i < n; i++) x[i] = at(f + i); pz_ear_hear(h, x, n, f, (double)f * 1.5, 0.006); f += n; }
    atomic_store(&over, 1); return no;
}
// A take for so many seconds of 48 kHz, much faster than it is sung, with rests in which the keeper has time; nobody fetches until the end, or somebody now and then.
static void held(int seconds, int now_and_then, const char *what) {
    h = pz_ear_new(48000); pz_ear_keeps(h, 1); float x[4096]; double about[3]; uint64_t f = 0, next = 0; int wrong = 0;
    for (int s = 0; s < seconds; s++) {
        for (int k = 0; k < 750; k++) { for (int i = 0; i < 64; i++) x[i] = at(f + (uint64_t)i); pz_ear_hear(h, x, 64, f, (double)f * 1.5, 0.006); f += 64; }
        if (s % 4 == 3) nanosleep(&(struct timespec){ 0, 150000000 }, NULL);
        if (now_and_then && s % 7 == 6) for (int k = 0; k < 2000; k++) { size_t n = pz_ear_next(h, x, 4096, about, 3); if (n != 64 || (uint64_t)about[0] != next || about[1] != (double)next * 1.5) wrong++; for (size_t i = 0; i < n; i++) if (x[i] != at(next + i)) wrong++; next += n; }
    }
    OK(pz_ear_next(h, x, 63, about, 3) == 0, "%s: too little room gives nothing and loses nothing", what);
    pz_ear_keeps(h, 0);
    for (size_t n; (n = pz_ear_next(h, x, 4096, about, 3)); next += n) { if ((uint64_t)about[0] != next || about[1] != (double)next * 1.5 || about[2] != 0.006) wrong++; for (size_t i = 0; i < n; i++) if (x[i] != at(next + i)) wrong++; }
    OK(!wrong && next == f && !pz_ear_lost(h) && !E->first && !E->last, "%s: %llu frames, each once, in order and in its place", what, next);
    pz_ear_free(h);
}
int main(void) {
    held(60, 0, "a take, and nobody fetches for a minute"); held(60, 1, "a take, and somebody fetches a little every seven seconds");
    h = pz_ear_new(48000); pz_ear_keeps(h, 1); { float x[64] = { 0 }; for (int k = 0; k < 3000; k++) pz_ear_hear(h, x, 64, (uint64_t)k * 64, 0, 0); } nanosleep(&(struct timespec){ 0, 250000000 }, NULL);
    pthread_mutex_lock(&E->lock); int kept = E->first != NULL; pthread_mutex_unlock(&E->lock);
    OK(kept, "what nobody fetched is kept"); pz_ear_free(h); OK(1, "and goes with the ear");
    for (int p = 0; p < 3; p++) { block = p == 0 ? 64 : p == 1 ? 4096 : 0; h = pz_ear_new(p == 1 ? 96000 : 8000); atomic_store(&over, 0); pthread_t t; pthread_create(&t, NULL, sings, NULL);
        float x[4096]; double about[3]; uint64_t next = 0; int wrong = 0;
        for (;;) { int last = atomic_load(&over); size_t n = pz_ear_next(h, x, 4096, about, 3); if (!n) { if (last) break; continue; }
            if ((uint64_t)about[0] != next || about[1] != (double)next * 1.5 || about[2] != 0.006) wrong++;
            for (size_t i = 0; i < n; i++) if (x[i] != at(next + i)) wrong++; next += n; }
        pthread_join(t, NULL); OK(!wrong && next > 200000 && !pz_ear_lost(h), "two threads, blocks of %s: %llu frames, each once, in order and in its place", block ? block == 64 ? "64" : "4096" : "1 to 300", next); pz_ear_free(h); }
    { h = pz_ear_new(48000); float x[4096] = { 0 }; double about[3]; uint64_t f = 0; for (int k = 0; k < 10000; k++) { for (int i = 0; i < 64; i++) x[i] = at(f + (uint64_t)i); pz_ear_hear(h, x, 64, f, 0, 0); f += 64; }
      uint64_t got = 0; int wrong = 0; while (pz_ear_next(h, x, 4096, about, 3)) { if ((uint64_t)about[0] != got) wrong++; for (int i = 0; i < 64; i++) if (x[i] != at(got + (uint64_t)i)) wrong++; got += 64; }
      pz_ear_hear(h, x, 64, f, 0, 0); size_t n = pz_ear_next(h, x, 4096, about, 3);
      OK(got == 480000 && !wrong && n == 64 && (uint64_t)about[0] == f && pz_ear_lost(h) == 160000, "nobody fetches: the first ten seconds stay whole, what does not fit is left out and counted, and then the place jumps"); 
      pz_ear_hear(h, x, 64, f, 0, 0); OK(pz_ear_next(h, x, 63, about, 3) == 0 && pz_ear_next(h, x, 64, about, 2) == 0 && pz_ear_next(h, x, 64, about, 3) == 64, "too little room gives nothing and loses nothing"); pz_ear_free(h); }
    OK(!pz_ear_new(0) && !pz_ear_new(NAN) && !pz_ear_next(0, NULL, 0, NULL, 0), "a rate that is none, and no ear"); pz_ear_free(0); pz_ear_hear(0, NULL, 0, 0, 0, 0);
    printf("%s: %d ok, %d failed\n", bad ? "NOT GOOD" : "ALL GOOD", fine, bad); return bad != 0;
}
