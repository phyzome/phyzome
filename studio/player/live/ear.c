#include "ear.h"
#include <pthread.h>
#include <stdatomic.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

typedef struct Piece { uint64_t at, frame; double song, way; size_t n; } Piece;
enum { PIECES = 1 << 17 };    // ten seconds of 16 frames at 192 kHz
// What the ring gave away because nobody fetched it: `at` of its pieces count from the beginning of `x`.
typedef struct Kept { struct Kept *next; Piece *p; float *x; size_t many, done; } Kept;
// `in`, `out`: pieces; `put`, `freed`: frames. The sound thread knows the ring alone. `lock` is for the two that empty it: whoever fetches, and the keeper.
typedef struct Ear {
    size_t room; float *x; Piece *p; uint64_t put; _Atomic uint64_t in, out, freed, lost;
    pthread_mutex_t lock; pthread_t keeper; int kept; _Atomic uint32_t keeps, ends; Kept *first, *last;
} Ear;
#define E ((Ear *)(uintptr_t)h)

uint64_t pz_ear_new(double rate) {
    if (!(rate >= 8000 && rate <= 400000)) return 0;
    Ear *e = calloc(1, sizeof *e); if (!e) return 0;
    e->room = (size_t)(10 * rate); e->x = calloc(e->room, sizeof *e->x); e->p = calloc(PIECES, sizeof *e->p);
    if (!e->x || !e->p) { free(e->x); free(e->p); free(e); return 0; }
    pthread_mutex_init(&e->lock, NULL);
    return (uint64_t)(uintptr_t)e;
}
static void copy_out(const Ear *e, uint64_t from, size_t n, float *out) {
    size_t at = (size_t)(from % e->room), first = n < e->room - at ? n : e->room - at;
    memcpy(out, e->x + at, first * sizeof *out); memcpy(out + first, e->x, (n - first) * sizeof *out);
}
// All that is in the ring goes behind what is kept. Without memory it stays where it is.
static void keep_all(Ear *e) {
    uint64_t o = atomic_load_explicit(&e->out, memory_order_relaxed), in = atomic_load_explicit(&e->in, memory_order_acquire);
    if (o == in) return;
    uint64_t from = e->p[o % PIECES].at; const Piece *end = &e->p[(in - 1) % PIECES]; size_t n = (size_t)(end->at + end->n - from), many = (size_t)(in - o);
    Kept *k = calloc(1, sizeof *k); if (!k) return;
    k->p = malloc(many * sizeof *k->p); k->x = malloc(n * sizeof *k->x); k->many = many;
    if (!k->p || !k->x) { free(k->p); free(k->x); free(k); return; }
    for (size_t i = 0; i < many; i++) { k->p[i] = e->p[(o + i) % PIECES]; k->p[i].at -= from; }
    copy_out(e, from, n, k->x);
    if (e->last) e->last->next = k; else e->first = k;
    e->last = k;
    atomic_store_explicit(&e->freed, from + n, memory_order_release); atomic_store_explicit(&e->out, in, memory_order_release);
}
static void *keeper(void *ref) {
    Ear *e = ref;
    while (!atomic_load_explicit(&e->ends, memory_order_acquire)) {
        nanosleep(&(struct timespec){ 0, 100000000 }, NULL);
        if (!atomic_load_explicit(&e->keeps, memory_order_acquire)) continue;
        pthread_mutex_lock(&e->lock);
        uint64_t o = atomic_load_explicit(&e->out, memory_order_relaxed), in = atomic_load_explicit(&e->in, memory_order_acquire);
        if (o != in && (e->first || e->p[(in - 1) % PIECES].at - e->p[o % PIECES].at > e->room / 5 || in - o > PIECES / 5)) keep_all(e);
        pthread_mutex_unlock(&e->lock);
    }
    return NULL;
}
void pz_ear_keeps(uint64_t h, uint32_t on) {
    if (!h) return;
    atomic_store_explicit(&E->keeps, on, memory_order_release);
    // From the one thread that fetches. If the Mac gives none, the ring is all there is, as before.
    if (on && !E->kept) E->kept = pthread_create(&E->keeper, NULL, keeper, E) == 0;
}
static void lets_first_go(Ear *e) { Kept *k = e->first; e->first = k->next; if (!e->first) e->last = NULL; free(k->p); free(k->x); free(k); }
void pz_ear_free(uint64_t h) {
    if (!h) return;
    if (E->kept) { atomic_store_explicit(&E->ends, 1, memory_order_release); pthread_join(E->keeper, NULL); }
    while (E->first) lets_first_go(E);
    pthread_mutex_destroy(&E->lock); free(E->x); free(E->p); free(E);
}
void pz_ear_hear(uint64_t h, const float *x, size_t n, uint64_t frame, double song, double way) {
    if (!h || !n) return;
    uint64_t in = atomic_load_explicit(&E->in, memory_order_relaxed);
    if (in - atomic_load_explicit(&E->out, memory_order_acquire) >= PIECES || E->put + n - atomic_load_explicit(&E->freed, memory_order_acquire) > E->room) { atomic_fetch_add_explicit(&E->lost, n, memory_order_release); return; }
    size_t at = (size_t)(E->put % E->room), first = n < E->room - at ? n : E->room - at;
    memcpy(E->x + at, x, first * sizeof *x); memcpy(E->x, x + first, (n - first) * sizeof *x);
    E->p[in % PIECES] = (Piece){ E->put, frame, song, way, n }; E->put += n;
    atomic_store_explicit(&E->in, in + 1, memory_order_release);
}
uint64_t pz_ear_lost(uint64_t h) { return h ? atomic_load_explicit(&E->lost, memory_order_acquire) : 0; }
static size_t next_of(uint64_t h, float *out, size_t n, double *about) {
    if (E->first) {
        Kept *k = E->first; Piece p = k->p[k->done]; if (p.n > n) return 0;
        memcpy(out, k->x + p.at, p.n * sizeof *out); about[0] = (double)p.frame; about[1] = p.song; about[2] = p.way;
        if (++k->done == k->many) lets_first_go(E);
        return p.n;
    }
    uint64_t o = atomic_load_explicit(&E->out, memory_order_relaxed);
    if (o == atomic_load_explicit(&E->in, memory_order_acquire)) return 0;
    Piece p = E->p[o % PIECES]; if (p.n > n) return 0;
    copy_out(E, p.at, p.n, out);
    about[0] = (double)p.frame; about[1] = p.song; about[2] = p.way;
    atomic_store_explicit(&E->freed, p.at + p.n, memory_order_release); atomic_store_explicit(&E->out, o + 1, memory_order_release);
    return p.n;
}
size_t pz_ear_next(uint64_t h, float *out, size_t n, double *about, size_t about_n) {
    if (!h || about_n < 3) return 0;
    pthread_mutex_lock(&E->lock); size_t got = next_of(h, out, n, about); pthread_mutex_unlock(&E->lock);
    return got;
}
