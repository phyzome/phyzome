// The way from live.c to the engine's strips (src/chain.blood), for a program in Blood: there `voice_play` and `voice_free` of live.h have these names,
// so that they meet no other chain. Before `pz_input_plays` there is none, and nothing is played by it. The checks in C bring chains of their own.
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>
typedef _Bool (*Row)(uint64_t h, const float *x, size_t n, float *l, size_t ln, float *r, size_t rn);
typedef _Bool (*Away)(uint64_t h);
static _Atomic(Row) row; static _Atomic(Away) away;
void pz_input_plays(Row play, Away put_away) { atomic_store(&away, put_away); atomic_store(&row, play); }
_Bool pz_input_row(uint64_t h, const float *x, size_t n, float *l, size_t ln, float *r, size_t rn) { Row f = atomic_load_explicit(&row, memory_order_acquire); return f && f(h, x, n, l, ln, r, rn); }
_Bool pz_input_away(uint64_t h) { Away f = atomic_load_explicit(&away, memory_order_acquire); return f && f(h); }
