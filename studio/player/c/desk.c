// Between the window and the sound card: two queues, one picture of where the
// song is, and CoreAudio, whose own thread calls the engine. Nothing here waits
// and nothing takes memory once it is open.
#include <AudioToolbox/AudioToolbox.h>
#include <CoreAudio/CoreAudio.h>
#include <mach/mach_time.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "dip.h"
#include "stay.h"

#define WORDS 8u
#define ASKS 1024u
#define GIVES 64u
#define PICTURE 8192u
#define USE_STEPS 200u
#define KIND_SEEK 4u
#define KIND_TURN 6u
#define KIND_BEND 7u
#define KIND_KEY 14u

typedef void (*Fill)(uint64_t side, uint64_t desk, float *out, size_t n);

typedef struct Desk {
    // window -> sound
    uint64_t asks[ASKS][WORDS];
    _Atomic uint32_t asks_in, asks_out;
    // sound -> window: songs that are no longer played
    uint64_t gives[GIVES];
    _Atomic uint32_t gives_in, gives_out;
    // the song that is played, lent to the one who changes it: the box it goes
    // in, and how far that is
    _Atomic uint64_t lend_box;
    _Atomic uint32_t lend;
    // where the song is; an odd number means it is being written
    _Atomic uint32_t version;
    _Atomic uint32_t picture[PICTURE];

    AudioComponentInstance unit;
    Fill fill;
    uint64_t side;
    double rate;
    uint32_t block;
    int silent, running;
    // For a run that opens nothing: a thread of its own is the clock.
    pthread_t clock;
    int clocked;
    _Atomic int clock_ends;
    AudioDeviceID device;
    double ns_per_tick;
    // A card that is opened away from the window, which it may keep waiting for seconds.
    pthread_t opener;
    _Atomic uint32_t opens;       // 0 nobody is at it, 1 somebody is, 2 it runs, 3 it did not open
    uint64_t again_at, wait_ns;   // not once more before then, and how long that was
    struct { uint64_t side; Fill fill; uint32_t rate, block, silent; } want;
    int soft;                     // its first block comes up from nothing

    // Measured on the sound thread.
    uint64_t overloads_before;   // of `overloads`, when this desk was made
    uint64_t heard_at;   // when the block being made leaves for the loudspeaker
    double next_time;
    Dip dip;
    uint64_t stayed;     // when the code was looked at last, on the window's thread
    _Atomic uint64_t blocks, late, gaps, worst_ns, frames_last, frames_most, dips;
    _Atomic uint64_t turns, turn_worst_ns, turn_sum_ns, loud, jumps, jump_worst_ns, jump_sum_ns, keys, key_worst_ns, key_sum_ns;
    _Atomic uint32_t use[USE_STEPS + 1u]; // how much of its time a block took, in halves of a percent
} Desk;

#define RELAX memory_order_relaxed
static uint64_t get64(_Atomic uint64_t *p) { return atomic_load_explicit(p, RELAX); }
static void add64(_Atomic uint64_t *p, uint64_t v) { atomic_fetch_add_explicit(p, v, RELAX); }
static void most64(_Atomic uint64_t *p, uint64_t v) { if (v > get64(p)) atomic_store_explicit(p, v, RELAX); }

// Told by a thread of the Mac's own, which may be on its way with it when the listener is taken away and the desk is freed.
// So it counts here, for all desks, and never touches one.
static _Atomic uint64_t overloads;

uint64_t pz_desk_new(void) {
    Desk *d = calloc(1u, sizeof(Desk));
    if (!d) return 0u;
    mach_timebase_info_data_t t;
    mach_timebase_info(&t);
    d->ns_per_tick = (double)t.numer / (double)t.denom;
    d->overloads_before = get64(&overloads);
    return (uint64_t)(uintptr_t)d;
}

uint64_t pz_desk_now(void) { return mach_absolute_time(); }

uint64_t pz_desk_before(uint64_t ns) {
    mach_timebase_info_data_t t;
    mach_timebase_info(&t);
    return mach_absolute_time() - ns * t.denom / t.numer;
}

// `since` is when the hand moved, in the clock of `pz_desk_now`.
uint32_t pz_desk_ask(uint64_t desk, const uint64_t *words, size_t n) {
    Desk *d = (Desk *)(uintptr_t)desk;
    if (!d || n != WORDS) return 0u;
    uint32_t in = atomic_load_explicit(&d->asks_in, RELAX);
    if (in - atomic_load_explicit(&d->asks_out, memory_order_acquire) >= ASKS) return 0u;
    memcpy(d->asks[in % ASKS], words, sizeof(uint64_t) * WORDS);
    atomic_store_explicit(&d->asks_in, in + 1u, memory_order_release);
    return 1u;
}

uint32_t pz_desk_next(uint64_t desk, uint64_t *words, size_t n) {
    Desk *d = (Desk *)(uintptr_t)desk;
    if (!d || n != WORDS) return 0u;
    uint32_t out = atomic_load_explicit(&d->asks_out, RELAX);
    if (out == atomic_load_explicit(&d->asks_in, memory_order_acquire)) return 0u;
    memcpy(words, d->asks[out % ASKS], sizeof(uint64_t) * WORDS);
    atomic_store_explicit(&d->asks_out, out + 1u, memory_order_release);
    int jump = words[0] == KIND_SEEK, key = words[0] == KIND_KEY;
    if ((jump || key || words[0] == KIND_TURN || words[0] == KIND_BEND) && words[7] != 0u && d->heard_at > words[7]) {
        uint64_t ns = (uint64_t)((double)(d->heard_at - words[7]) * d->ns_per_tick);
        add64(jump ? &d->jumps : key ? &d->keys : &d->turns, 1u);
        add64(jump ? &d->jump_sum_ns : key ? &d->key_sum_ns : &d->turn_sum_ns, ns);
        most64(jump ? &d->jump_worst_ns : key ? &d->key_worst_ns : &d->turn_worst_ns, ns);
    }
    return 1u;
}

uint32_t pz_desk_give(uint64_t desk, uint64_t song) {
    Desk *d = (Desk *)(uintptr_t)desk;
    uint32_t in = atomic_load_explicit(&d->gives_in, RELAX);
    if (in - atomic_load_explicit(&d->gives_out, memory_order_acquire) >= GIVES) return 0u;
    d->gives[in % GIVES] = song;
    atomic_store_explicit(&d->gives_in, in + 1u, memory_order_release);
    return 1u;
}

uint64_t pz_desk_fetch(uint64_t desk) {
    Desk *d = (Desk *)(uintptr_t)desk;
    uint32_t out = atomic_load_explicit(&d->gives_out, RELAX);
    if (out == atomic_load_explicit(&d->gives_in, memory_order_acquire)) return 0u;
    uint64_t song = d->gives[out % GIVES];
    atomic_store_explicit(&d->gives_out, out + 1u, memory_order_release);
    return song;
}

uint64_t pz_desk_lend_box(uint64_t desk) { return atomic_load_explicit(&((Desk *)(uintptr_t)desk)->lend_box, memory_order_acquire); }
void pz_desk_lend_with(uint64_t desk, uint64_t box) { atomic_store_explicit(&((Desk *)(uintptr_t)desk)->lend_box, box, memory_order_release); }
uint32_t pz_desk_lending(uint64_t desk) { return atomic_load_explicit(&((Desk *)(uintptr_t)desk)->lend, memory_order_acquire); }
// Only from the step it is at, so that two who want it do not both get it.
uint32_t pz_desk_lend(uint64_t desk, uint32_t from, uint32_t to) {
    return atomic_compare_exchange_strong_explicit(&((Desk *)(uintptr_t)desk)->lend, &from, to, memory_order_acq_rel, memory_order_acquire) ? 1u : 0u;
}
// The song came back too late and the sound stopped for it.
void pz_desk_gap(uint64_t desk) { add64(&((Desk *)(uintptr_t)desk)->gaps, 1u); }
void pz_desk_nap(uint32_t us) { usleep(us); }
uint64_t pz_desk_ago(uint64_t from) {
    mach_timebase_info_data_t t;
    mach_timebase_info(&t);
    return (mach_absolute_time() - from) * t.numer / t.denom;
}

void pz_desk_show(uint64_t desk, const float *p, size_t n) {
    Desk *d = (Desk *)(uintptr_t)desk;
    if (n > PICTURE) n = PICTURE;
    uint32_t v = atomic_load_explicit(&d->version, RELAX);
    atomic_store_explicit(&d->version, v + 1u, RELAX);
    atomic_thread_fence(memory_order_release);
    for (size_t i = 0; i < n; i++) {
        uint32_t bits;
        memcpy(&bits, p + i, 4u);
        atomic_store_explicit(&d->picture[i], bits, RELAX);
    }
    atomic_store_explicit(&d->version, v + 2u, memory_order_release);
}

// Not zero: `p` holds one whole picture. The number changes with each picture.
uint32_t pz_desk_look(uint64_t desk, float *p, size_t n) {
    Desk *d = (Desk *)(uintptr_t)desk;
    if (n > PICTURE) n = PICTURE;
    for (int tries = 0; tries < 50; tries++) {
        uint32_t v = atomic_load_explicit(&d->version, memory_order_acquire);
        if (v & 1u) continue;
        for (size_t i = 0; i < n; i++) {
            uint32_t bits = atomic_load_explicit(&d->picture[i], RELAX);
            memcpy(p + i, &bits, 4u);
        }
        atomic_thread_fence(memory_order_acquire);
        if (atomic_load_explicit(&d->version, RELAX) == v) return v;
    }
    return 0u;
}

static OSStatus on_block(void *ref, AudioUnitRenderActionFlags *flags, const AudioTimeStamp *when,
                         UInt32 bus, UInt32 frames, AudioBufferList *io) {
    (void)bus;
    Desk *d = ref;
    if (!io || io->mNumberBuffers != 1u || !io->mBuffers[0].mData) return noErr;
    float *out = io->mBuffers[0].mData;
    uint32_t room = io->mBuffers[0].mDataByteSize / (2u * (uint32_t)sizeof(float));
    if (frames > room) frames = room;
    uint64_t began = mach_absolute_time();
    d->heard_at = (when->mFlags & kAudioTimeStampHostTimeValid) ? when->mHostTime : began;
    int gap = 0;
    if (when->mFlags & kAudioTimeStampSampleTimeValid) {
        gap = get64(&d->blocks) > 0u && when->mSampleTime > d->next_time + 0.5;
        if (gap) add64(&d->gaps, 1u);
        d->next_time = when->mSampleTime + frames;
    }
    d->fill(d->side, (uint64_t)(uintptr_t)d, out, (size_t)frames * 2u);
    const double has = (double)frames * 1e9 / d->rate;
    const int soft = d->soft;
    d->soft = 0;
    if (dips(&d->dip, out, frames, (double)(mach_absolute_time() - began) * d->ns_per_tick > has, gap || soft) && !soft) add64(&d->dips, 1u);
    float top = 0.0f;
    for (uint32_t i = 0; i < frames * 2u; i++) { float a = out[i] < 0.0f ? -out[i] : out[i]; if (a > top) top = a; }
    if (top > 0.0f) add64(&d->loud, 1u);
    if (d->silent) {
        memset(out, 0, (size_t)frames * 2u * sizeof(float));
        *flags |= kAudioUnitRenderAction_OutputIsSilence;
    }
    double took = (double)(mach_absolute_time() - began) * d->ns_per_tick;
    uint32_t part = (uint32_t)(took / has * (double)USE_STEPS);
    atomic_fetch_add_explicit(&d->use[part > USE_STEPS ? USE_STEPS : part], 1u, RELAX);
    if (took > has) add64(&d->late, 1u);
    most64(&d->worst_ns, (uint64_t)took);
    atomic_store_explicit(&d->frames_last, frames, RELAX);
    most64(&d->frames_most, frames);
    add64(&d->blocks, 1u);
    return noErr;
}

static OSStatus on_overload(AudioObjectID id, UInt32 n, const AudioObjectPropertyAddress *a, void *ref) {
    (void)id; (void)n; (void)a; (void)ref;
    add64(&overloads, 1u);
    return noErr;
}

static const AudioObjectPropertyAddress OVERLOAD = {
    kAudioDeviceProcessorOverload, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain };

// Asks the device for short blocks. The system may change the device, for
// example when headphones are plugged in, so the window calls this now and then.
void pz_desk_check(uint64_t desk) {
    Desk *d = (Desk *)(uintptr_t)desk;
    if (!d) return;
    // Also while another card plays the song.
    if (d->fill && (double)(mach_absolute_time() - d->stayed) * d->ns_per_tick > 2e9) { stays((const void *)d->fill, 0); d->stayed = mach_absolute_time(); }
    if (!d->unit) return;
    AudioDeviceID now = 0u;
    UInt32 size = sizeof(now);
    if (AudioUnitGetProperty(d->unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0, &now, &size) != noErr) return;
    if (now == d->device || now == 0u) return;
    if (d->device) AudioObjectRemovePropertyListener(d->device, &OVERLOAD, on_overload, d);
    d->device = now;
    AudioObjectAddPropertyListener(now, &OVERLOAD, on_overload, d);
    UInt32 block = d->block;
    AudioUnitSetProperty(d->unit, kAudioDevicePropertyBufferFrameSize, kAudioUnitScope_Global, 0, &block, sizeof(block));
}

// What a check does to the card of memory, whichever desk it is of. A card that has stopped stays so; only another one runs.
static _Atomic uint32_t made_age, made_gone, made_slow_ms;
// 0 all is well again, 1 it stops and can be opened again, 2 it stops and cannot, 3 opening one takes two seconds.
void pz_desk_made_up(uint32_t what) {
    if (what == 3u) { atomic_store(&made_slow_ms, 2000u); return; }
    if (what == 0u) atomic_store(&made_slow_ms, 0u);
    atomic_store(&made_gone, what == 2u);
    if (what != 0u) atomic_fetch_add(&made_age, 1u);
}

// Asks for one block after the other in step with time, as a card does. What comes is silenced and goes nowhere.
static void *from_memory(void *ref) {
    Desk *d = ref;
    const uint32_t age = atomic_load(&made_age);
    float out[2u * 4096u];
    const double ticks = (double)d->block * 1e9 / d->rate / d->ns_per_tick;
    double next = (double)mach_absolute_time(), frame = 0.0;
    while (!atomic_load_explicit(&d->clock_ends, memory_order_acquire)) {
        if (atomic_load(&made_age) != age) { usleep(2000u); continue; }
        AudioBufferList io = { 1u, { { 2u, d->block * 2u * (uint32_t)sizeof(float), out } } };
        AudioTimeStamp when = { .mSampleTime = frame, .mHostTime = (uint64_t)(next + ticks), .mFlags = kAudioTimeStampSampleTimeValid | kAudioTimeStampHostTimeValid };
        AudioUnitRenderActionFlags flags = 0u;
        on_block(d, &flags, &when, 0u, d->block, &io);
        frame += d->block;
        next += ticks;
        const double now = (double)mach_absolute_time();
        // Held for a while by the Mac: it does not run after what it missed.
        if (now - next > 2e8 / d->ns_per_tick) next = now;
        if (next > now) mach_wait_until((uint64_t)next);
    }
    return NULL;
}

static void closes(Desk *d) {
    if (d && d->clocked) {
        atomic_store_explicit(&d->clock_ends, 1, memory_order_release);
        pthread_join(d->clock, NULL);
        d->clocked = 0;
        d->running = 0;
        return;
    }
    if (!d || !d->unit) return;
    AudioOutputUnitStop(d->unit);
    if (d->device) AudioObjectRemovePropertyListener(d->device, &OVERLOAD, on_overload, d);
    AudioUnitUninitialize(d->unit);
    AudioComponentInstanceDispose(d->unit);
    d->unit = NULL;
    d->device = 0u;
    d->running = 0;
}

// Waits for one that is being opened.
void pz_desk_stop(uint64_t desk) {
    Desk *d = (Desk *)(uintptr_t)desk;
    if (d && atomic_load_explicit(&d->opens, memory_order_acquire) != 0u) {
        pthread_join(d->opener, NULL);
        atomic_store_explicit(&d->opens, 0u, memory_order_release);
    }
    closes(d);
}

uint32_t pz_desk_start(uint64_t desk, uint64_t side, Fill fill, uint32_t rate, uint32_t block, uint32_t silent) {
    Desk *d = (Desk *)(uintptr_t)desk;
    if (!d || !fill || d->unit || d->clocked || block < 1u || block > 4096u) return 0u;
    d->side = side;
    d->fill = fill;
    d->rate = rate;
    d->block = block;
    d->silent = silent != 0u;
    d->dip = (Dip){ 0u, 0u };
    stays((const void *)fill, 1);
    d->stayed = mach_absolute_time();
    // Silent is without a card: no output of the Mac is opened, not even for silence.
    if (d->silent) {
        if (atomic_load(&made_slow_ms)) usleep(atomic_load(&made_slow_ms) * 1000u);
        if (atomic_load(&made_gone)) return 0u;
        atomic_store_explicit(&d->clock_ends, 0, memory_order_release);
        d->clocked = pthread_create(&d->clock, NULL, from_memory, d) == 0;
        d->running = d->clocked;
        return (uint32_t)d->clocked;
    }
    AudioComponentDescription what = { kAudioUnitType_Output, kAudioUnitSubType_DefaultOutput, kAudioUnitManufacturer_Apple, 0u, 0u };
    AudioComponent c = AudioComponentFindNext(NULL, &what);
    if (!c || AudioComponentInstanceNew(c, &d->unit) != noErr) { d->unit = NULL; return 0u; }
    AudioStreamBasicDescription f = {
        .mSampleRate = rate, .mFormatID = kAudioFormatLinearPCM,
        .mFormatFlags = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked,
        .mBytesPerPacket = 8u, .mFramesPerPacket = 1u, .mBytesPerFrame = 8u, .mChannelsPerFrame = 2u, .mBitsPerChannel = 32u };
    AURenderCallbackStruct cb = { on_block, d };
    pz_desk_check(desk);
    if (AudioUnitSetProperty(d->unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 0, &f, sizeof(f)) != noErr ||
        AudioUnitSetProperty(d->unit, kAudioUnitProperty_SetRenderCallback, kAudioUnitScope_Input, 0, &cb, sizeof(cb)) != noErr ||
        AudioUnitInitialize(d->unit) != noErr || AudioOutputUnitStart(d->unit) != noErr) {
        closes(d);
        return 0u;
    }
    d->running = 1;
    return 1u;
}

static void *opens(void *ref) {
    Desk *d = ref;
    closes(d);
    d->soft = 1;
    const uint32_t runs = pz_desk_start((uint64_t)(uintptr_t)d, d->want.side, d->want.fill, d->want.rate, d->want.block, d->want.silent);
    atomic_store_explicit(&d->opens, runs ? 2u : 3u, memory_order_release);
    return NULL;
}

// As pz_desk_start, but the window does not wait: it asks again and again until this gives 1. What was open is closed first.
// After one that did not open the next is tried a quarter of a second later, then twice as long each time, 4 s at most.
// Meanwhile the window leaves the desk's card alone.
uint32_t pz_desk_opens(uint64_t desk, uint64_t side, Fill fill, uint32_t rate, uint32_t block, uint32_t silent) {
    Desk *d = (Desk *)(uintptr_t)desk;
    if (!d) return 0u;
    uint32_t at = atomic_load_explicit(&d->opens, memory_order_acquire);
    if (at == 1u) return 0u;
    if (at == 0u) {
        if (mach_absolute_time() < d->again_at) return 0u;
        d->want.side = side; d->want.fill = fill; d->want.rate = rate; d->want.block = block; d->want.silent = silent != 0u;
        // Memory answers at once.
        if (silent && !atomic_load(&made_slow_ms)) opens(d);
        else {
            atomic_store_explicit(&d->opens, 1u, memory_order_release);
            if (pthread_create(&d->opener, NULL, opens, d) == 0) return 0u;
            atomic_store_explicit(&d->opens, 3u, memory_order_release);
        }
        at = atomic_load_explicit(&d->opens, memory_order_acquire);
    } else pthread_join(d->opener, NULL);
    atomic_store_explicit(&d->opens, 0u, memory_order_release);
    if (at == 2u) {
        d->again_at = 0u;
        d->wait_ns = 0u;
        // Meanwhile it was wanted silent, or no longer: once more.
        return d->want.silent == (silent != 0u);
    }
    d->wait_ns = d->wait_ns == 0u ? 250000000u : d->wait_ns < 2000000000u ? 2u * d->wait_ns : 4000000000u;
    d->again_at = mach_absolute_time() + (uint64_t)((double)d->wait_ns / d->ns_per_tick);
    return 0u;
}

// No card is open and nobody is opening one: the window may play here itself.
uint32_t pz_desk_shut(uint64_t desk) {
    Desk *d = (Desk *)(uintptr_t)desk;
    return atomic_load_explicit(&d->opens, memory_order_acquire) == 0u && !d->unit && !d->clocked;
}

// blocks, late, gaps, overloads, worst ns, frames of the last block, the longest
// block, turns, worst and sum ns from a turn to the loudspeaker, blocks with
// sound, then how much of its time a block took in 1/10 percent: half of them,
// 99 of 100, 999 of 1000; then jumps to another place, worst and sum ns, and keys likewise; at last
// the times a late block was made a dip.
void pz_desk_counts(uint64_t desk, uint64_t *out, size_t n) {
    Desk *d = (Desk *)(uintptr_t)desk;
    if (!d || n < 21u) return;
    _Atomic uint64_t *from[11] = { &d->blocks, &d->late, &d->gaps, &overloads, &d->worst_ns, &d->frames_last,
        &d->frames_most, &d->turns, &d->turn_worst_ns, &d->turn_sum_ns, &d->loud };
    for (int i = 0; i < 11; i++) out[i] = get64(from[i]);
    out[3] -= d->overloads_before;
    uint64_t all = 0u, sum = 0u;
    for (uint32_t i = 0; i <= USE_STEPS; i++) all += atomic_load_explicit(&d->use[i], RELAX);
    out[14] = get64(&d->jumps); out[15] = get64(&d->jump_worst_ns); out[16] = get64(&d->jump_sum_ns);
    out[17] = get64(&d->keys); out[18] = get64(&d->key_worst_ns); out[19] = get64(&d->key_sum_ns);
    out[20] = get64(&d->dips);
    const double at[3] = { 0.5, 0.99, 0.999 };
    int k = 0;
    out[11] = out[12] = out[13] = 0u;
    for (uint32_t i = 0; i <= USE_STEPS && k < 3; i++) {
        sum += atomic_load_explicit(&d->use[i], RELAX);
        while (k < 3 && all > 0u && (double)sum >= at[k] * (double)all) out[11 + k++] = (uint64_t)(i + 1u) * 5u;
    }
}

// Whether an output of the Mac is open for this desk.
uint32_t pz_desk_opened(uint64_t desk) { return ((Desk *)(uintptr_t)desk)->unit != NULL; }

void pz_desk_free(uint64_t desk) {
    pz_desk_stop(desk);
    free((void *)(uintptr_t)desk);
}

// The dip by itself, for its test: `missing` is kept in the first of `state`.
void pz_dip(float *state, size_t n, float *out, size_t numbers, uint32_t late, uint32_t gap) {
    if (n < 1u) return;
    Dip d = { (uint32_t)state[0], 0u };
    dips(&d, out, numbers / 2u, late != 0u, gap != 0u);
    state[0] = (float)d.missing;
}
