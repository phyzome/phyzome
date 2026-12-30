// Hearing oneself through a chain, and recording dry. Nothing here knows the sound card: `live_in`
// and `live_out` are called by it, or by a check with made-up sound. Those two never wait and take no memory.
#pragma once
#include <stdatomic.h>
#include <stdint.h>
#include <stddef.h>

uint32_t voice_fit(const float *x, size_t n, uint32_t which, double *out, size_t out_n);
uint64_t voice_new(uint32_t which, const double *set, size_t n, double tempo);
uint32_t voice_late(uint32_t which);
_Bool voice_play(uint64_t h, const float *x, size_t n, float *l, size_t ln, float *r, size_t rn);
_Bool voice_free(uint64_t h);

// dB. And however loud it is asked for, the own voice never leaves this program above VOICE_TOP: -9 dB. Below 0 dB the
// ceiling comes down with the slider, as if no chain gave more than full scale, and it rises with the soft beginning: a chain
// that is far too loud begins softly as well. A take that is played has the same ceiling and the same half second.
#define LISTEN_FIRST (-20.0)
#define LISTEN_MOST 12.0
#define VOICE_TOP 0.355f
// Voice and take together have that ceiling too, and with the music nothing leaves above ALL_TOP: -6 dB.
#define ALL_TOP 0.5f

enum { CELL = 16, HALF = 16, PHASES = 512, RING = 1 << 16, REC = 1 << 21, PAST = 4096, LATEST = 240 };
// How somebody hears themselves. Only through this program does anything of the input leave it.
enum { WAY_OFF, WAY_CARD, WAY_HERE };

// A finished sound at the rate of the output; it does not change while the live side may read it.
typedef struct Sound { float *l, *r; size_t n; } Sound;

typedef struct Taps { int half; double scale; float *w; } Taps;

// Studio's own song: `n` numbers, left and right in turn, always at 48 kHz, whatever the card runs at. Called on the sound thread.
typedef void (*SongFill)(uint64_t side, uint64_t desk, float *out, size_t n);

// Which frame of the song sounded at the frame `stream` of what SongFill gave (counted from its first call), or -1 while the song stood.
// Asked on the sound thread for what was at the ear a moment ago: at most a second back. It never waits and takes no memory.
typedef int64_t (*SongWhere)(uint64_t side, uint64_t desk, int64_t stream);
// Tells a chain which frame of the song its next 16 frames belong to, or -1: `strip_at` of the engine.
typedef _Bool (*ChainAt)(uint64_t chain, int64_t frame);
// Before the first row of a chain that takes the place of another: `strip_follow` of the engine, so that rooms and echoes ring on. Called
// once for each change, on the sound thread; it never waits and takes no memory.
typedef _Bool (*ChainAfter)(uint64_t chain, uint64_t before);

// Turns a knob of a chain: `strip_set` of the engine. On the sound thread, which alone may touch a chain once it is handed over.
typedef _Bool (*ChainTurn)(uint64_t chain, uint32_t knob, float value);
typedef struct Turn { uint64_t chain; uint32_t knob; float value; } Turn;
enum { TURNS = 256 };

typedef struct Live {
    double rate_in, rate_out;
    int loose;            // two cards with a clock each
    int never;            // 1: a loudspeaker is open, so nothing of the input may leave, whatever is asked for. Set once, before the first block; nothing takes it back.
    uint32_t block;
    int slack;            // frames of silence laid in front, so that every block finds enough
    Taps up, down;
    double step_up, step_down, pos_up, pos_down, drift, level;
    // One card: both places are worked out from whole counts. Added up step by step, the rounding is a whole frame after some hours, and that is a click.
    uint64_t ups, outs; double up_from;
    // what comes in
    float ring[RING]; _Atomic uint64_t came;
    // 48 kHz, finished, both sides
    float pl[PAST], pr[PAST]; uint64_t made;
    float dry[256]; uint64_t cells;    // the plain sound, to be mixed with a chain that is up to LATEST frames late
    // chains: the one that plays, the one that goes; a new one waits in `next`, an old one is put down in `back`
    uint64_t now, old; _Atomic uint32_t now_late; uint32_t old_late; int fade;
    _Atomic uint64_t next, back; _Atomic uint32_t next_late; uint64_t soon; uint32_t soon_late, tries;
    // knobs on their way to the sound thread, in the order they were turned
    Turn turns[TURNS]; _Atomic uint32_t turns_in, turns_out;
    // Louder than what was heard before comes up over half a second: `was` and `is` are the two powers while the new chain runs unheard.
    double was, is; float rise, old_rise;
    // The take first: card.c says until when a block may work on a chain (0: nobody does). After that a chain is silent, and one that is it three times in a second goes.
    uint64_t began, until, row_took, short_in, shorts[2], gone; int hushed; float last_l, last_r; _Atomic int fell, chained; _Atomic uint32_t hushes;    // `hushes`: blocks in which a chain had to be silent
    // the song: read at `song_out` / rate_out * 48000 of its frames; `song_made` are there
    SongFill fill; uint64_t side, desk, song_made, song_out; Taps song_down; float *sl, *sr, *pairs; float song_at; _Atomic float song;
    // where the song was when the input was sung: `in_first` is the first frame of the last block in, `way` s from the microphone to the ear
    SongWhere where; ChainAt chain_at; ChainAfter chain_after; ChainTurn chain_turn; uint64_t in_first, song_first; double way; int64_t row_at;
    // Two cards: what the input's thread says of it, both at once (`told` is odd while it writes): the frame `told_first` of the input belongs to
    // the frame `told_song` of the song. NAN: not known yet. `dried`: too little came in, and it is silent until enough lies ready again.
    _Atomic uint32_t told; _Atomic uint64_t told_first; _Atomic double told_song; double tells_song; uint64_t tells_first; int dried;
    _Atomic int hears, behind; _Atomic uint32_t tests; _Atomic int test_ends; uint32_t tested; double test_left; float test_at, test_song; _Atomic float testing;    // see live_way, live_behind and live_test
    float amount_at, listen_at, voice_at, beat_at, take_at;
    // asked for by the window; `listen` and `voice` only through live_listen and live_level
    _Atomic float amount, voice, beat, take; _Atomic int listen;
    _Atomic uint32_t ask, done;   // see live_go
    _Atomic(const Sound *) beat_sound, take_sound; _Atomic int64_t take_shift; _Atomic int record;
    uint32_t in_seen, out_seen;
    int64_t place; float run_at, run_to; _Atomic int64_t at; _Atomic int runs;
    // the recording on its way to the disk
    float *rec; _Atomic uint64_t rec_in, rec_out, rec_lost; _Atomic int recs;
    _Atomic double heard_time, sung_time;    // when the first frame of the beat leaves and when the first frame of the recording came in, in s
    // guard: for everything, and before it one for the own voice alone
    float hold, voice_hold, take_hold, both_hold, take_in; int hot, back_soft;
    // Does it howl? See `asks` and `mutes` in live.c.
    double lately[4], loud_before; int mute, mute_pause, mute_wait, suspect, since; _Atomic int held; _Atomic uint32_t mutes;
    double sum, lies[40], before, down_at; int part, have, asking, probe, wait, pause, sure; float duck, duck_to, was_loud; _Atomic uint32_t probes;
    // For how many parts of 50 ms (20, at most 40) the input has to be even, within what ratio of power (3.2), before it is asked; and
    // whether a weak howl gets two seconds to come back. A string dies away slowly: a guitar takes 40, 1.6 and 1. Set before the first block.
    int even_for, patient; double even_by;
    _Atomic uint32_t played, refused;    // rows a chain has played, and rows it would not
    float out_at; _Atomic int leave, left;             // see live_leave
    _Atomic double lag;                  // two cards: frames of the input that really lie ready
    _Atomic int howled;
    // for the window: since the last question
    _Atomic float top_in, top_out, least; _Atomic uint32_t gaps;
} Live;

Live *live_new(double rate_in, double rate_out, uint32_t block, int loose);
void live_free(Live *);
/// Before the first block: from where the song comes. It begins at half its level. 0: no memory.
int live_song(Live *, SongFill, uint64_t side, uint64_t desk);
/// How loud the song is in the headphones: 0 to 1.
void live_song_level(Live *, double);
/// Which frame of the song, at 48 kHz, counted from its first call, the next frame of `live_out` plays.
double live_song_place(const Live *);
/// Frames of the output's rate by which the chain's way through this program is later, without the card.
double live_late(const Live *);
void live_in(Live *, const float *x, uint32_t n, double when);
void live_out(Live *, float *l, float *r, uint32_t n, double when);
/// Two cards: from the input's thread before its live_in, which frame of the song (as live_song_place counts) belongs to its first frame; NAN: nobody knows.
void live_tells(Live *, double song);

// ---- from the window's thread
/// Hands over a chain and puts away the one that is done.
void live_chain(Live *, uint64_t chain, uint32_t late);
void live_tidy(Live *);
/// Turns a knob of a chain that was handed over. 0: no room just now; ask again.
int live_turn(Live *, uint64_t chain, uint32_t knob, float value);
/// 0 the bare sound, 1 a chain is on its way, 2 one is heard, 3 it was too much work and is gone: the bare sound, until another comes.
int live_chained(const Live *);
/// Starts beat, take and recording together at their first frame, whichever are set. Set `beat_sound`, `take_sound` and `record` only while nothing runs.
void live_go(Live *);
void live_halt(Live *);
/// Hearing oneself. Each time it is switched on, whatever stood before, it begins at LISTEN_FIRST and comes in over half a second.
/// With `never` these three do nothing: live_listen, live_way (it stays WAY_OFF) and live_test.
void live_listen(Live *, int on);
/// WAY_OFF, WAY_CARD or WAY_HERE. With the first two not a bit of the input goes on: neither into the chain nor out. Any change switches hearing oneself off.
void live_way(Live *, int way);
/// 1: an old take is heard in one's place, so oneself is silent. 0: back over half a second, as loud as it was. The switch stays as it is.
void live_behind(Live *, int on);
/// Everything is silent for TEST_FOR seconds, the song too, and then comes back over half a second. Again: from the beginning.
void live_test(Live *);
/// A test that still runs ends now: somebody is counted in. The song is back in 10 ms, for the first click; oneself over the same half second.
void live_test_ends(Live *);
#define TEST_FOR 3.0
/// How loud one hears oneself, in dB: -40 and less is silence, LISTEN_MOST the most. Louder takes up to half a second, softer 10 ms.
void live_level(Live *, double db);
/// Where a slider that stood at `from` when it was taken hold of may go: from below it stops at 0 dB, and only a new pull from there goes on.
double live_pull(double from, double to);
/// Everything fades to nothing in 10 ms; `left` says when it has. Before a card is stopped.
void live_leave(Live *);
/// Whether the sound thread has seen the last wish, so that sounds may be exchanged.
int live_still(Live *);
