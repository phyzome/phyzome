// What was sung, on its way from the sound thread to the window's: a ring of ten seconds. The sound thread copies its block into it and
// does nothing else: it never waits and takes no memory. Everything that has to be thought about happens where it is fetched.
#pragma once
#include <stddef.h>
#include <stdint.h>
uint64_t pz_ear_new(double rate);
/// After pz_input_stop only.
void pz_ear_free(uint64_t h);
/// The `dry` of pz_input_start, with this handle as `dry_to`.
void pz_ear_hear(uint64_t h, const float *x, size_t n, uint64_t frame, double song, double way);
/// The next block, at most `n` frames, and how many; 0: none is there, or `n` is less than it has. `about`: its first frame in the card's
/// count, the song's frame that left with it, and the way in s (see DryOut in card.h). If the ring was full, blocks are missing: `frame` jumps,
/// or nothing more comes. One thread at a time.
size_t pz_ear_next(uint64_t h, float *out, size_t n, double *about, size_t about_n);
/// 1: a take is on. From then on a small thread keeps what nobody has fetched for two seconds, for as long as nobody does, so that a menu that stays
/// open or a window that is being pulled ends no take. pz_ear_next gives it first, in its order. 0: only the ring again, and what is kept stays to be fetched.
void pz_ear_keeps(uint64_t h, uint32_t on);
/// How many frames there was no room for, since it was made. They came after all that pz_ear_next has still to give at that moment.
uint64_t pz_ear_lost(uint64_t h);
