// One device for input and headphones, and a card of memory that opens nothing.
// The Mac's sound cards, through CoreAudio alone. Changes no rate and no setting of a card; the length of the blocks is this program's own wish.
#pragma once
#include "live.h"
#include <CoreAudio/CoreAudio.h>
typedef struct CardInfo { AudioDeviceID id; char name[128]; char uid[128]; int ins, outs; double rate; int speakers; } CardInfo;    // What sound that leaves it comes out of, `speakers`. 0: it has no way out.
// 1: surely a loudspeaker: the Mac's own, AirPlay, or its name says so. 2: joined out of several devices, or made by a program, so nobody can see where it ends.
// 3: a person has to say it: all others, the Mac's own jack too. 3 is opened by card_start_headphones and card_start_speakers, 1 by card_start_speakers, 2 by none.
int cards(CardInfo *out, int most);
// What the Mac is given to call back with. The Mac does not promise that nobody is still inside, or on the way, when it has been told to
// stop; so it never gets a pointer to anything that is freed, but such a door, one for each start, which is kept for good (a few bytes).
// Whoever comes in counts themselves in and finds nothing behind it once it is closed; closing waits until the last one is out.
typedef struct Door { _Atomic(void *) to; _Atomic int inside; } Door;
/// Sets `moved` whenever a card comes or goes, until the door it gives back is closed with cards_unwatch.
Door *cards_watch(_Atomic int *moved);
void cards_unwatch(Door *);

// What came in, dry and untouched, on the sound thread, for the recorder: `n` frames, of which the first is `frame` in the card's own
// count, from 0 (a jump in it is a gap; it only ever grows, and where the card's own count goes back or was missing, there is a jump); `song`: the frame of the song, at 48 kHz, that leaves with the first frame of this same block; `way`:
// seconds from when the first frame of this block was sung until that frame of the song is at the ear. So what is sung in time with the
// song's frame s is the frame `frame` + ((s - `song`) / 48000 + `way`) * rate.
typedef void (*DryOut)(uint64_t to, const float *x, size_t n, uint64_t frame, double song, double way);

// When a device takes its frames, by its own count and the Mac's time. Each block's time is a little rough, so it is followed slowly.
// More than 5 ms off several times in a row, and alike, is a step.
typedef struct Clock { double at, next, first, from, since, off, spread, step, left; uint32_t seen; int alike; _Atomic uint32_t told; _Atomic double frames, time; } Clock;    // the frame `next` is due at `at`; `step`: s the time went on without the count; `left`: s the count has left out

typedef struct Card {
    AudioDeviceID in, out; int in_channel, out_channel; double rate_in, rate_out; uint32_t block_in, block_out;
    Live *live; AudioDeviceIOProcID p_in, p_out;    // `p_in` only with two devices
    int pair; Clock by_in, by_out;    // two devices: see card_start
    _Atomic uint32_t said; _Atomic double said_song, said_at, said_stood;    // from the output's thread, all at once (`said` is odd while it writes): this frame of the song is at the ear at this second, and it has stood so many s
    double way, song_next, extra, apart, has_song, has_at, has_stood; int agreed, has;    // the input's thread: `way` as in DryOut, the same for as long as they run
    _Atomic uint32_t blocks_in;
    int memory; uint64_t turns, turns_in; double memory_way;    // a card of memory: see card_memory
    int aloud;                      // a loudspeaker is open: see card_start_speakers. Every start sets it anew
    int guitar;                     // set before the start: the question whether it howls waits longer, as a string is even for longer than a voice
    SongWhere where; ChainAt chain_at; ChainAfter chain_after; ChainTurn chain_turn;    // for live.c, set before the start; may be NULL
    DryOut dry; uint64_t dry_to; double first_time, last_way; int begun; uint64_t next;    // `next`: the frame that follows without a gap
    _Atomic(Door *) door; struct { AudioObjectID id; AudioObjectPropertyAddress a; } ears[6]; int many_ears;
    int ins; _Atomic float tops[16];             // the loudest of each input since the last question, whichever is chosen
    double ms_in, ms_out;           // the card's own word: its delay on the way in and out, without the block
    _Atomic double ms_way;          // from the first frame of a block at the card to that block's place at the way out, by the times the card gives
    _Atomic int gone; _Atomic uint32_t blocks, late, odd; _Atomic double worst;
    float mono[4096], l[4096], r[4096]; char why[200];
} Card;
// Whose word there is for what stands at the end of the cable.
enum { PLAIN, SAID, ALOUD };
/// 0 and a reason in `why`, or 1. `in` and `out`: the device of the input and that of the headphones, the same or two, always named by the person;
/// there is no usual one. Two have a clock and a thread each. DryOut then gets the same as from one: `song` goes by the times both say, `way` is the
/// same all the time, and where the headphones left something out, so many frames of the input are left out as well, as one device would have done.
/// Nothing comes to it before both have run for half a second.
/// `in_channel` -1: none is chosen yet; only the levels are looked at, and nothing is heard of oneself. Set `dry` and `dry_to` before.
int card_start(Card *, AudioDeviceID in, AudioDeviceID out, int in_channel, int out_channel, uint32_t block, SongFill, uint64_t side, uint64_t desk);
/// The same, and the person has said that these are headphones. Never call it without that word. card_start without it opens no device any more: it
/// says whether it is a loudspeaker, or that somebody has to say what it is.
int card_start_headphones(Card *, AudioDeviceID in, AudioDeviceID out, int in_channel, int out_channel, uint32_t block, SongFill, uint64_t side, uint64_t desk);
/// The same with a loudspeaker for the song, and only this call opens one. While it is open nobody hears themselves, whatever is asked for: not a bit
/// of the input leaves this program. That holds for whatever is named here, also if it is headphones. One joined out of several is refused here as well.
int card_start_speakers(Card *, AudioDeviceID in, AudioDeviceID out, int in_channel, int out_channel, uint32_t block, SongFill, uint64_t side, uint64_t desk);
/// The same without any device: nothing of CoreAudio is asked, and card_turn takes the place of the card's call. `way`: what it says of its own delay, in s. `aloud` 1: as if it were a loudspeaker.
int card_memory(Card *, int aloud, double rate, int inputs, int in_channel, uint32_t block, double way, SongFill, uint64_t side, uint64_t desk);
/// Two of them, each with its own rate and block; card_turn_in and card_turn_out are their calls, each from a thread of its own if one likes, with the
/// second `at` which that device gives for the first frame. `way_in`, `way_out`: what each says of its own delay, in s.
int card_memory_pair(Card *, int aloud, double rate_in, double rate_out, int inputs, int in_channel, uint32_t block_in, uint32_t block_out, double way_in, double way_out, SongFill, uint64_t side, uint64_t desk);
int card_turn_in(Card *, const float *x, uint32_t left_out, double at);
int card_turn_out(Card *, float *out, uint32_t left_out, double at);
/// One block of a card of memory: `x` has `inputs` numbers for each frame, or is NULL for silence, and `out` gets left and right in turn.
/// `left_out` NO_COUNT: this block comes without its count.
#define NO_COUNT 0xffffffffu
/// `left_out`: so many frames before it the card has skipped.
/// 0: it is stopped, and `out` is as it was. A stop on another thread waits until this is back.
int card_turn(Card *, const float *x, float *out, uint32_t left_out);
/// When it is back, neither `fill` nor `dry` runs or is called again. Never from inside one of them.
void card_quiet(Card *c);
void card_stop(Card *);
/// All of it in ms: from the microphone to the ear.
double card_delay(const Card *);
/// Two devices: how many frames the input has taken and in how many s of the Mac's time, then the same of the headphones, each since five
/// seconds after it was opened (a count that begins anew is added to what was measured before). From it follows how much longer a take is than its song. 0, and all 0: one device, or not measured.
int card_clocks(const Card *, double *four);
/// Which inputs have a signal, one bit each, from their loudest of late: above -50 dB, and at most 20 dB below the loudest of them.
uint32_t card_signals(const float *tops, int n);
