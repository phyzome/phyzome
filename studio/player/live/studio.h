// What Studio calls. Everything is a number, a pointer with its length or a function, as with player/c/desk.c.
// Order: new, start (or start_memory), then as often as one likes listen, level, song, chain, look; stop; free. All from the window's thread.
#pragma once
#include <stddef.h>
#include <stdint.h>
typedef void (*InputFill)(uint64_t side, uint64_t desk, float *out, size_t n);
typedef void (*InputDry)(uint64_t to, const float *x, size_t n, uint64_t frame, double song, double way);   // see DryOut in card.h

uint64_t pz_input_new(void);
void pz_input_free(uint64_t h);
/// The devices, a line for each: uid, name, inputs, outputs, rate, and what its way out is; a tab between. 0: it has none; 1: surely a loudspeaker (the Mac's
/// own, AirPlay, or its name says so); 2: joined out of several or made by a program; 3: the person has to say it, for all others, the Mac's own jack too.
/// 3 is opened by pz_input_start_headphones and pz_input_start_speakers, 1 by pz_input_start_speakers, 2 by none.
/// Gives back the length; nothing is opened.
size_t pz_input_devices(uint8_t *out, size_t n);
/// 1 whenever a device has come or gone since the last question.
uint32_t pz_input_moved(uint64_t h);
/// Opens the one device a person has named, for the input and for the headphones. 
/// Ask the Mac for the microphone before: without the permission it starts all the same and gives only silence.
/// `input` -1: none is chosen yet, only the levels. `output`: the first of the two ways out. `kind` 0 voice, 1 guitar: for the question whether it howls.
/// `dry` may be NULL. 1, or 0 and pz_input_why has a sentence. Studio's own card has to be stopped before.
uint32_t pz_input_start(uint64_t h, const uint8_t *uid, size_t uid_n, int32_t input, uint32_t output, uint32_t block, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to);
/// The same with two devices, `uid` for the input and `ears` for the headphones; if they are the same it is one. The rate in place 12 of the look is that of
/// the input, which the take has. See card_start for what `dry` gets. Block after block is counted (place 6) only as long as both of them run.
uint32_t pz_input_start_two(uint64_t h, const uint8_t *uid, size_t uid_n, const uint8_t *ears, size_t ears_n, int32_t input, uint32_t output, uint32_t block, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to);
/// The same after the person has said "These are headphones". Never call it without that word. Without it pz_input_start and _start_two open no real device; they say why. `uid` and `ears` may be the same.
uint32_t pz_input_start_headphones(uint64_t h, const uint8_t *uid, size_t uid_n, const uint8_t *ears, size_t ears_n, int32_t input, uint32_t output, uint32_t block, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to);
/// The only call that opens a loudspeaker: `ears` is it then, all else as with two devices. As long as it is open nobody hears themselves, whatever is
/// asked for: pz_input_way stays at 0, pz_input_listen stays off, pz_input_test gives 0, and pz_input_why says why. Nothing in this program takes that back but
/// a stop and a start with headphones. It holds for whatever is named here, headphones too. The take is dry and lies where it would with headphones.
/// An interface that lets the input through by itself, at its own knob, is beyond this program.
uint32_t pz_input_start_speakers(uint64_t h, const uint8_t *uid, size_t uid_n, const uint8_t *ears, size_t ears_n, int32_t input, uint32_t output, uint32_t block, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to);
/// 1: opened in this way, 0: with headphones, or not at all.
uint32_t pz_input_speakers(uint64_t h);
/// Two in memory, each with its rate, its block and its delay in s; pz_input_turn_in and _out are their calls. `at`: the second that device gives for the block's first frame; no number: none.
uint32_t pz_input_start_memory_two(uint64_t h, double rate_in, double rate_out, uint32_t inputs, int32_t input, uint32_t block_in, uint32_t block_out, double way_in, double way_out, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to);
/// One and two in memory, as if opened with pz_input_start_speakers.
uint32_t pz_input_start_memory_speakers(uint64_t h, double rate, uint32_t inputs, int32_t input, uint32_t block, double way, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to);
uint32_t pz_input_start_memory_two_speakers(uint64_t h, double rate_in, double rate_out, uint32_t inputs, int32_t input, uint32_t block_in, uint32_t block_out, double way_in, double way_out, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to);
uint32_t pz_input_turn_in(uint64_t h, const float *x, size_t x_n, uint32_t left_out, double at);
uint32_t pz_input_turn_out(uint64_t h, float *out, size_t out_n, uint32_t left_out, double at);
/// The same in memory: opens nothing and asks CoreAudio for nothing. pz_input_turn is the card's call then, from whichever one thread; none may run while it is started.
uint32_t pz_input_start_memory(uint64_t h, double rate, uint32_t inputs, int32_t input, uint32_t block, double way, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to);
/// One block: `x` as many numbers as inputs times block, or none for silence; `out` twice the block. `out` must be there. 0: the lengths are wrong, or it is stopped. `left_out` frames are skipped before.
uint32_t pz_input_turn(uint64_t h, const float *x, size_t x_n, float *out, size_t out_n, uint32_t left_out);
/// Six numbers: the four of card_clocks, then the rate of the input and that of the headphones. 0: it is one device or none, 1: measured, 2: not, or not yet.
uint32_t pz_input_clocks(uint64_t h, double *out, size_t n);
/// As if the plug were pulled out of a card of memory.
void pz_input_pull(uint64_t h);
/// Out softly, then closed. When it comes back nobody is called any more: neither `fill` nor `dry`; it waits for one that runs.
/// Never from inside one of them, and neither may ever wait for the thread that stops: it would wait for them. After pz_input_free nothing at all may be called with `h`, no turn either.
void pz_input_stop(uint64_t h);
/// The same for a card that stands still, on a thread of its own: the Mac may keep whoever stops it. This handle is good for `left` and `free`
/// only from then on. `left` is 1 once nobody calls the song any more; `free` waits for that.
void pz_input_leave(uint64_t h);
uint32_t pz_input_left(uint64_t h);
// For a check with the card of memory: the next stop takes so long, as with a card that does not answer.
void pz_input_held(uint64_t h, uint32_t ms);
size_t pz_input_why(uint64_t h, uint8_t *out, size_t n);
/// The one choice on the input card: 0 off, 1 through the card itself, 2 through PHYZOME. 0 after every start. With 0 and 1 not a bit of the input
/// leaves, whatever else is asked for; the take is the same with each of them. Any change switches hearing oneself off, so it begins at -20 dB again;
/// from 2 to 0 or 1 it fades and is silent to the bit after a tenth of a second or a little more.
void pz_input_way(uint64_t h, uint32_t way);
/// What the song does on the row one sings into, told whenever it changes: 0 it stands, 1 it counts in, 2 it records, 3 it plays. `take`: from here on the
/// row has one; `muted`: the row is. Gives back 1 if the old take is to be heard, and then oneself is silent; 0 if not, and then oneself may be heard: never both.
/// Tell it also while the input is closed; it is remembered, so an input opened in the middle of the song keeps to it.
/// It is decided when 3 begins, and stays so until something else than 3 is told. Afterwards one comes back over half a second, as loud as before.
uint32_t pz_input_song_does(uint64_t h, uint32_t what, uint32_t take, uint32_t muted);
/// "Test it": all is silent for 3 s, the song and oneself, and comes back over half a second. Whoever still hears themselves has the card's own way on.
/// 0 while a take is counted in or recorded, and before the start; one that still runs when 1 or 2 is told ends there: the
/// song is back after 10 ms, for the first click, and oneself over half a second. Place 19 of the look counts it down.
uint32_t pz_input_test(uint64_t h);
/// Before the start, for the engine's strips: `where` says which frame of the song sounded at a frame of what `fill` gave, or -1; `at` is strip_at. With them a tremolo
/// swings while singing as it will in the song. NULL and NULL: nobody is told. `where` is called on the sound thread and, like `fill`, never after the stop.
typedef int64_t (*InputWhere)(uint64_t side, uint64_t desk, int64_t stream);
typedef _Bool (*InputAt)(uint64_t chain, int64_t frame);
void pz_input_place(uint64_t h, InputWhere where, InputAt at);
/// Before the start, for the engine's strips: `after` is strip_follow. With it rooms and echoes ring on when another chain comes. NULL: they end with the old one.
typedef _Bool (*InputAfter)(uint64_t chain, uint64_t before);
void pz_input_follow(uint64_t h, InputAfter after);
/// Before the start: `turn` is strip_set of the engine. Once a chain is handed over only the sound thread touches it, so its knobs are turned with
/// pz_input_chain_turn, in the order they come. 0: there is no room for it just now, ask again.
typedef _Bool (*InputKnob)(uint64_t chain, uint32_t knob, float value);
void pz_input_turns(uint64_t h, InputKnob turn);
uint32_t pz_input_chain_turn(uint64_t h, uint64_t chain, uint32_t knob, float value);
/// 0 the bare sound, 1 a chain is on its way in, 2 one is heard, 3 it took too much of the card's time and is gone, 4 no input runs.
uint32_t pz_input_chained(uint64_t h);
/// How much of its own time a chain needs for some sound, 1: all of it. Not on the sound's thread nor the window's: some tens of ms. The chain has heard the sound then.
double pz_input_chain_cost(uint64_t chain);
/// Hearing oneself, if the choice is 2: off after every start; on begins at -20 dB each time, over half a second.
void pz_input_listen(uint64_t h, uint32_t on);
void pz_input_level(uint64_t h, double db);
/// Where the slider may go that stood at `from` when it was taken hold of: one pull stops at 0 dB.
double pz_input_pull_to(double from, double to);
/// How loud the song is in the headphones, 0 to 1; a half after every start.
void pz_input_song(uint64_t h, double level);
/// What one hears oneself through: a handle that voice_play knows, so many 48 kHz frames late. It is put away with voice_free here, in every case. 0: it is none, or more than 240 frames late, and all stays as it is.
uint32_t pz_input_chain(uint64_t h, uint64_t chain, uint32_t late);
/// How it stands, as many as fit; what is `since` begins anew with each look:
/// 0 runs, 1 the device is gone or changed: stop now, 2 it howled and hearing oneself was switched off, 3 loudest in since, 4 loudest out since,
/// 5 least of the ceiling for everything since (1: it did nothing), 6 blocks, 7 late blocks, 8 the most of its time a block took, 9 gaps, 10 odd blocks (wrong length, or no time; if these rise while 6 stands still, the device does not keep to its block and stays silent: say so),
/// 11 ms from the microphone to the ear, 12 rate, 13 block, 14 inputs, 15 inputs with a signal, a bit each, 16 whether one hears oneself, 17 its level in dB as asked for,
/// 18 rows the chain would not play, 19 s of silence left in a test, 20 to 35 the loudest of each input since,
/// 36 pieces of 16 frames in which the chain had to be silent since the start, because the time of the block was over.
void pz_input_look(uint64_t h, double *out, size_t n);
