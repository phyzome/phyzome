#include "studio.h"
#include "card.h"
#include <mach/mach_time.h>
#include <math.h>
#include <pthread.h>
#include <pthread/qos.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef struct Input { Card card; _Atomic int moved; Door *watched; double level; uint32_t held_ms; pthread_t goes; int leaves; _Atomic int left; int old_take; uint32_t does; SongWhere where; ChainAt at; ChainAfter after; ChainTurn turn; } Input;
#define IN ((Input *)(uintptr_t)h)

uint64_t pz_input_new(void) { return (uint64_t)(uintptr_t)calloc(1, sizeof(Input)); }
void pz_input_free(uint64_t h) { if (!h) return; if (IN->leaves) pthread_join(IN->goes, NULL); card_stop(&IN->card); cards_unwatch(IN->watched); free(IN); }
size_t pz_input_devices(uint8_t *out, size_t n) {
    CardInfo list[32]; int many = cards(list, 32); size_t at = 0;
    for (int i = 0; i < many; i++) {
        for (char *p = list[i].name; *p; p++) if (*p == '\t' || *p == '\n') *p = ' ';
        char line[400]; int k = snprintf(line, sizeof line, "%s\t%s\t%d\t%d\t%.0f\t%d\n", list[i].uid, list[i].name, list[i].ins, list[i].outs, list[i].rate, list[i].speakers);
        if (k > 0 && (size_t)k < sizeof line && at + (size_t)k <= n) { memcpy(out + at, line, (size_t)k); at += (size_t)k; }
    }
    return at;
}
uint32_t pz_input_moved(uint64_t h) { if (!h) return 0; if (!IN->watched) IN->watched = cards_watch(&IN->moved); return atomic_exchange(&IN->moved, 0) != 0; }

static int twice(uint64_t h) { if (IN->card.live) snprintf(IN->card.why, sizeof IN->card.why, "It is running already."); return IN->card.live != NULL; }
static uint32_t begins(uint64_t h, int good) { if (good) { IN->level = LISTEN_FIRST; live_behind(IN->card.live, IN->old_take); } return good != 0; }
// What the sound thread has to know from its first block on; card.c hands it to the live part before anything runs.
static void before(uint64_t h) { IN->card.where = IN->where; IN->card.chain_at = IN->at; IN->card.chain_after = IN->after; IN->card.chain_turn = IN->turn; }
static AudioDeviceID named(const CardInfo *list, int many, const uint8_t *uid, size_t n) { for (int i = 0; i < many; i++) if (n && strlen(list[i].uid) == n && !memcmp(list[i].uid, uid, n)) return list[i].id; return 0; }
uint32_t pz_input_start(uint64_t h, const uint8_t *uid, size_t uid_n, int32_t input, uint32_t output, uint32_t block, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to) {
    return pz_input_start_two(h, uid, uid_n, uid, uid_n, input, output, block, kind, fill, side, desk, dry, dry_to);
}
static uint32_t starts(uint64_t h, int how, const uint8_t *uid, size_t uid_n, const uint8_t *ears, size_t ears_n, int32_t input, uint32_t output, uint32_t block, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to) {
    if (!h || twice(h)) return 0;
    CardInfo list[32]; int many = cards(list, 32); AudioDeviceID id = named(list, many, uid, uid_n), out = named(list, many, ears, ears_n);
    if (!id || !out) { snprintf(IN->card.why, sizeof IN->card.why, !uid_n || !ears_n ? "No device is chosen." : id ? how == ALOUD ? "The loudspeaker is not connected any more." : "The headphones are not connected any more." : "This device is not connected any more."); return 0; }
    IN->card.dry = dry; IN->card.dry_to = dry_to; IN->card.guitar = kind == 1;
    before(h); return begins(h, (how == ALOUD ? card_start_speakers : how == SAID ? card_start_headphones : card_start)(&IN->card, id, out, input, (int)output, block, fill, side, desk));
}
uint32_t pz_input_start_two(uint64_t h, const uint8_t *uid, size_t uid_n, const uint8_t *ears, size_t ears_n, int32_t input, uint32_t output, uint32_t block, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to) { return starts(h, PLAIN, uid, uid_n, ears, ears_n, input, output, block, kind, fill, side, desk, dry, dry_to); }
uint32_t pz_input_start_headphones(uint64_t h, const uint8_t *uid, size_t uid_n, const uint8_t *ears, size_t ears_n, int32_t input, uint32_t output, uint32_t block, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to) { return starts(h, SAID, uid, uid_n, ears, ears_n, input, output, block, kind, fill, side, desk, dry, dry_to); }
uint32_t pz_input_start_speakers(uint64_t h, const uint8_t *uid, size_t uid_n, const uint8_t *ears, size_t ears_n, int32_t input, uint32_t output, uint32_t block, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to) { return starts(h, ALOUD, uid, uid_n, ears, ears_n, input, output, block, kind, fill, side, desk, dry, dry_to); }
static uint32_t in_memory(uint64_t h, int aloud, double rate, uint32_t inputs, int32_t input, uint32_t block, double way, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to) {
    if (!h || twice(h)) return 0;
    IN->card.dry = dry; IN->card.dry_to = dry_to; IN->card.guitar = kind == 1;
    before(h); return begins(h, card_memory(&IN->card, aloud, rate, (int)inputs, input, block, way, fill, side, desk));
}
uint32_t pz_input_start_memory(uint64_t h, double rate, uint32_t inputs, int32_t input, uint32_t block, double way, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to) { return in_memory(h, 0, rate, inputs, input, block, way, kind, fill, side, desk, dry, dry_to); }
uint32_t pz_input_start_memory_speakers(uint64_t h, double rate, uint32_t inputs, int32_t input, uint32_t block, double way, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to) { return in_memory(h, 1, rate, inputs, input, block, way, kind, fill, side, desk, dry, dry_to); }
static uint32_t in_memory_two(uint64_t h, int aloud, double rate_in, double rate_out, uint32_t inputs, int32_t input, uint32_t block_in, uint32_t block_out, double way_in, double way_out, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to) {
    if (!h || twice(h)) return 0;
    IN->card.dry = dry; IN->card.dry_to = dry_to; IN->card.guitar = kind == 1;
    before(h); return begins(h, card_memory_pair(&IN->card, aloud, rate_in, rate_out, (int)inputs, input, block_in, block_out, way_in, way_out, fill, side, desk));
}
uint32_t pz_input_start_memory_two(uint64_t h, double rate_in, double rate_out, uint32_t inputs, int32_t input, uint32_t block_in, uint32_t block_out, double way_in, double way_out, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to) { return in_memory_two(h, 0, rate_in, rate_out, inputs, input, block_in, block_out, way_in, way_out, kind, fill, side, desk, dry, dry_to); }
uint32_t pz_input_start_memory_two_speakers(uint64_t h, double rate_in, double rate_out, uint32_t inputs, int32_t input, uint32_t block_in, uint32_t block_out, double way_in, double way_out, uint32_t kind, InputFill fill, uint64_t side, uint64_t desk, InputDry dry, uint64_t dry_to) { return in_memory_two(h, 1, rate_in, rate_out, inputs, input, block_in, block_out, way_in, way_out, kind, fill, side, desk, dry, dry_to); }
uint32_t pz_input_turn_in(uint64_t h, const float *x, size_t x_n, uint32_t left_out, double at) { return h && (!x_n || x_n == (size_t)IN->card.ins * IN->card.block_in) && card_turn_in(&IN->card, x_n ? x : NULL, left_out, at); }
uint32_t pz_input_turn_out(uint64_t h, float *out, size_t out_n, uint32_t left_out, double at) { return h && out && out_n == 2 * (size_t)IN->card.block_out && card_turn_out(&IN->card, out, left_out, at); }
uint32_t pz_input_turn(uint64_t h, const float *x, size_t x_n, float *out, size_t out_n, uint32_t left_out) {
    if (!h || !out || out_n != 2 * (size_t)IN->card.block_out || (x_n && x_n != (size_t)IN->card.ins * IN->card.block_out)) return 0;
    return card_turn(&IN->card, x_n ? x : NULL, out, left_out) != 0;
}
uint32_t pz_input_clocks(uint64_t h, double *out, size_t n) { if (!h || n < 6 || !IN->card.live || !IN->card.pair) return 0; out[4] = IN->card.rate_in; out[5] = IN->card.rate_out; return card_clocks(&IN->card, out) ? 1 : 2; }
void pz_input_pull(uint64_t h) { if (h && IN->card.memory) atomic_store(&IN->card.gone, 1); }
static void lets_go(uint64_t h) { if (IN->card.memory && IN->held_ms) usleep(IN->held_ms * 1000); IN->held_ms = 0; card_quiet(&IN->card); }
void pz_input_held(uint64_t h, uint32_t ms) { if (h) IN->held_ms = ms; }
void pz_input_stop(uint64_t h) { if (h) { lets_go(h); card_stop(&IN->card); } }
static void *puts_away(void *of) { uint64_t h = (uint64_t)(uintptr_t)of; lets_go(h); atomic_store(&IN->left, 1); return NULL; }
void pz_input_leave(uint64_t h) { if (h && !IN->leaves) { IN->leaves = pthread_create(&IN->goes, NULL, puts_away, IN) == 0; if (!IN->leaves) puts_away(IN); } }
uint32_t pz_input_left(uint64_t h) { return !h || atomic_load(&IN->left); }
size_t pz_input_why(uint64_t h, uint8_t *out, size_t n) { size_t k = h ? strlen(IN->card.why) : 0; if (k > n) k = n; if (k) memcpy(out, IN->card.why, k); return k; }

uint32_t pz_input_speakers(uint64_t h) { return h && IN->card.live && IN->card.live->never; }
// Over a loudspeaker it would howl. live.c lets nothing out by itself; this is so that whoever asks is told.
static int never(uint64_t h) { if (!pz_input_speakers(h)) return 0; snprintf(IN->card.why, sizeof IN->card.why, "The song comes out of a loudspeaker, so nobody can hear themselves: it would howl. That needs headphones."); return 1; }
void pz_input_listen(uint64_t h, uint32_t on) { if (h && IN->card.live) { if (on && never(h)) on = 0; on = on && atomic_load(&IN->card.live->hears) == WAY_HERE; live_listen(IN->card.live, on != 0); if (on) IN->level = LISTEN_FIRST; } }
void pz_input_way(uint64_t h, uint32_t way) { if (way && never(h)) way = 0; if (h && IN->card.live) live_way(IN->card.live, way <= WAY_HERE ? (int)way : WAY_OFF); }
uint32_t pz_input_song_does(uint64_t h, uint32_t what, uint32_t take, uint32_t muted) {
    // Kept also while the input is closed: it may be opened in the middle of the song.
    if (!h) return 0;
    if (what != 3) IN->old_take = 0; else if (IN->does != 3) IN->old_take = take && !muted;
    IN->does = what;
    if (IN->card.live) { live_behind(IN->card.live, IN->old_take); if (what == 1 || what == 2) live_test_ends(IN->card.live); }
    return IN->old_take != 0;
}
uint32_t pz_input_test(uint64_t h) { if (!h || !IN->card.live || never(h) || IN->does == 1 || IN->does == 2) return 0; live_test(IN->card.live); return 1; }
void pz_input_place(uint64_t h, InputWhere where, InputAt at) { if (h) { IN->where = where; IN->at = at; } }
void pz_input_follow(uint64_t h, InputAfter after) { if (h) IN->after = after; }
void pz_input_turns(uint64_t h, InputKnob turn) { if (h) IN->turn = turn; }
uint32_t pz_input_chain_turn(uint64_t h, uint64_t chain, uint32_t knob, float value) { return h && IN->card.live && live_turn(IN->card.live, chain, knob, value); }
uint32_t pz_input_chained(uint64_t h) { return h && IN->card.live ? (uint32_t)live_chained(IN->card.live) : 4; }
// How much of a block's time a chain takes, on the fastest of a few tries: a thread beside the window is often put off for a while.
double pz_input_chain_cost(uint64_t chain) {
    if (!chain) return 0;
    const qos_class_t was = qos_class_self(); pthread_set_qos_class_self_np(QOS_CLASS_USER_INTERACTIVE, 0);
    double best = INFINITY; float x[CELL], l[CELL], r[CELL]; uint32_t dice = 1; mach_timebase_info_data_t t; mach_timebase_info(&t);
    // Loud tones and hiss for a fifth of a second a try, and once what is left when it has gone quiet.
    double all[2] = { INFINITY, INFINITY };
    for (int quiet = 0; quiet < 2; quiet++) for (int k = 0; k < 4; k++) { uint64_t from = mach_absolute_time();
        for (int i = 0; i < 600; i++) { for (int n = 0; n < CELL; n++) { dice = dice * 1664525u + 1013904223u; double s = (i * CELL + n) / 48000.0; x[n] = quiet ? 0 : 0.3f * (float)sin(2 * M_PI * 220 * s) + 0.1f * (float)((int32_t)dice / 2147483648.0); } if (!voice_play(chain, x, CELL, l, CELL, r, CELL)) goto none; }
        double is = (double)(mach_absolute_time() - from) * t.numer / t.denom / 1e9 / 0.2; if (is < all[quiet]) all[quiet] = is; }
    best = fmax(all[0], all[1]);
none:
    pthread_set_qos_class_self_np(was == QOS_CLASS_UNSPECIFIED ? QOS_CLASS_DEFAULT : was, 0); return best;
}
void pz_input_level(uint64_t h, double db) { if (h && IN->card.live) { live_level(IN->card.live, db); IN->level = db > -40 ? fmin(db, LISTEN_MOST) : -40; } }
double pz_input_pull_to(double from, double to) { return live_pull(from, to); }
void pz_input_song(uint64_t h, double level) { if (h && IN->card.live) live_song_level(IN->card.live, level); }
uint32_t pz_input_chain(uint64_t h, uint64_t chain, uint32_t late) { if (!chain) return 0; if (!h || !IN->card.live || late > LATEST) { voice_free(chain); return 0; } live_chain(IN->card.live, chain, late); return 1; }

void pz_input_look(uint64_t h, double *out, size_t n) {
    double v[37] = { 0 }; Card *c = h ? &IN->card : NULL; Live *l = c ? c->live : NULL;
    if (l) {
        live_tidy(l); float tops[16]; for (int i = 0; i < 16; i++) { tops[i] = atomic_exchange(&c->tops[i], 0); v[20 + i] = tops[i]; }
        v[0] = 1; v[1] = atomic_load(&c->gone); v[2] = atomic_load(&l->howled); v[3] = atomic_exchange(&l->top_in, 0); v[4] = atomic_exchange(&l->top_out, 0); v[5] = atomic_exchange(&l->least, 1);
        v[6] = atomic_load(&c->blocks); if (c->pair) v[6] = fmin(v[6], atomic_load(&c->blocks_in)); v[7] = atomic_load(&c->late); v[8] = atomic_load(&c->worst); v[9] = atomic_load(&l->gaps); v[10] = atomic_load(&c->odd);
        v[11] = card_delay(c); v[12] = c->rate_in; v[13] = c->block_out; v[14] = c->ins; v[15] = card_signals(tops, c->ins); v[16] = atomic_load(&l->listen); v[17] = IN->level; v[18] = atomic_load(&l->refused); v[19] = atomic_load(&l->testing); v[36] = atomic_load(&l->hushes);
    }
    if (n > 37) n = 37;
    memcpy(out, v, n * sizeof *out);
}
