// The right level: one gain in front of a chain for a whole session, one behind it for each sound. Drives and compressors answer to the level, so without this they sound different.
//   in front:  the sound's `made_for` less the session's `level`, both peaks in dBFS. Worked out once; never measured while somebody plays.
//   behind:    so much that every sound is as loud as the bare instrument. Worked out by playing the session's loud playing through the
//              chain, in a thread of its own (never the sound card's, nor the window's): about an eighth of a second for six seconds of sound.
// The dry file is never touched. Whoever plays the take in the song uses the same two numbers.
#pragma once
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>

/// What came of six seconds of somebody's hardest playing. Only after LEVEL_SET is there a number.
enum { LEVEL_SET, LEVEL_SHORT, LEVEL_CLIPS, LEVEL_NOTHING, LEVEL_SOFT };
/// `x`: one side, at the card's rate, as it came in. `level`: its highest peak in dBFS, -30 to 0, for the session. `near_top`: over -3 dB, less gain on the card would be safer.
int level_hardest(const float *x, size_t n, double rate, double *level, int *near_top);
/// The factor in front of the chain: 1 if the sound does not say what it was made for (NAN). A session's level under -30 dB counts as -30, and it is never more than 18 dB up.
double level_front(double made_for, double level);

/// How loud (LUFS, two sides, 48 kHz), as the level of a session is measured. -100: nothing in it. Needs memory; NAN if there is none.
double level_loud(const float *l, const float *r, size_t n);

/// How much louder than the bare instrument a sound is wanted, and the least and most it may be turned.
typedef struct Level { double plus, least, most; } Level;
static const Level LEVEL_GUITAR = { 1.5, 0.05, 8 };        // 1.5 dB louder, a drive is denser than a bare string
static const Level LEVEL_VOICE = { 0, 0.0630957344480193, 15.8489319246111 };   // as loud as it came in, by 24 dB at most
/// Works out the factor behind a chain. `chain`: a fresh one of its own, with nothing behind it yet, never the one that plays; it is not
/// freed. What is there to be louder (Boost) is off in it. `x`: the session's loud playing, one side at 48 kHz, half a second to a minute.
/// `ask` and `mine`: it gives up as soon as `*ask` is another number than `mine`, because something newer is wanted; NULL: it goes to the end.
/// 1: `behind` is set. 0: it gave up, or the chain would not play; `behind` stays.
int level_behind(uint64_t chain, double front, Level want, const float *x, size_t n, const _Atomic uint32_t *ask, uint32_t mine, double *behind);
/// Until somebody has played their hardest: six seconds of plucked chords made up here, peak -12 dB. `x`: 288000 frames.
enum { LEVEL_MADE_UP = 288000 };
void level_made_up(float *x);
