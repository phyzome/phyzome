#include "card.h"
#include <mach/mach_time.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static double tick; // seconds
static double seconds(uint64_t host) { if (tick == 0) { mach_timebase_info_data_t t; mach_timebase_info(&t); tick = 1e-9 * t.numer / t.denom; } return host * tick; }
static AudioObjectPropertyAddress at(AudioObjectPropertySelector what, int scope) {
    AudioObjectPropertyAddress a = { what, scope == 0 ? kAudioObjectPropertyScopeGlobal : scope == 1 ? kAudioObjectPropertyScopeInput : kAudioObjectPropertyScopeOutput, kAudioObjectPropertyElementMain };
    return a;
}
static int get(AudioObjectID id, AudioObjectPropertySelector what, int scope, void *to, UInt32 size) { AudioObjectPropertyAddress a = at(what, scope); return AudioObjectGetPropertyData(id, &a, 0, NULL, &size, to) == noErr; }
static uint32_t number(AudioObjectID id, AudioObjectPropertySelector what, int scope) { uint32_t v = 0; return get(id, what, scope, &v, 4) ? v : 0; }
static void text(AudioObjectID id, AudioObjectPropertySelector what, char *to, size_t n) { CFStringRef s = NULL; to[0] = 0; if (get(id, what, 0, &s, sizeof s) && s) { CFStringGetCString(s, to, (CFIndex)n, kCFStringEncodingUTF8); CFRelease(s); } }
static AudioBufferList *layout(AudioDeviceID id, int scope) {
    AudioObjectPropertyAddress a = at(kAudioDevicePropertyStreamConfiguration, scope); UInt32 size = 0;
    if (AudioObjectGetPropertyDataSize(id, &a, 0, NULL, &size) != noErr || size < sizeof(UInt32)) return NULL;
    AudioBufferList *b = calloc(1, size + sizeof(AudioBufferList));
    if (AudioObjectGetPropertyData(id, &a, 0, NULL, &size, b) != noErr) { free(b); return NULL; }
    return b;
}
static int channels(AudioDeviceID id, int scope) { AudioBufferList *b = layout(id, scope); int n = 0; if (b) for (UInt32 i = 0; i < b->mNumberBuffers; i++) n += (int)b->mBuffers[i].mNumberChannels; free(b); return n; }
static double rate_of(AudioDeviceID id) { Float64 r = 0; get(id, kAudioDevicePropertyNominalSampleRate, 0, &r, sizeof r); return r; }

// 0 to 3 as in CardInfo. The name is in the Mac's language; what the card calls its way out is not.
static int speaks(AudioDeviceID id, const char *name) {
    const uint32_t way = number(id, kAudioDevicePropertyTransportType, 0);
    // In a joined device the loudspeaker stands behind another name, and nobody tells the outer one when a plug is pulled inside.
    if (way == kAudioDeviceTransportTypeAggregate || way == kAudioDeviceTransportTypeAutoAggregate || way == kAudioDeviceTransportTypeVirtual || number(id, kAudioObjectPropertyClass, 0) == kAudioAggregateDeviceClassID) return 2;
    if (channels(id, 2) < 1) return 0;
    const uint32_t to = number(id, kAudioDevicePropertyDataSource, 2);
    // A name counts, except where the Mac itself says that it only guesses what is in its jack.
    if (to == 'ispk' || way == kAudioDeviceTransportTypeAirPlay || (!(to == 'espk' && way == kAudioDeviceTransportTypeBuiltIn) && strcasestr(name, "speaker"))) return 1;
    return 3;
}
int cards(CardInfo *out, int most) {
    AudioObjectPropertyAddress a = at(kAudioHardwarePropertyDevices, 0); UInt32 size = 0; AudioDeviceID ids[64];
    if (AudioObjectGetPropertyDataSize(kAudioObjectSystemObject, &a, 0, NULL, &size) != noErr) return 0;
    if (size > sizeof ids) size = sizeof ids;
    if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &a, 0, NULL, &size, ids) != noErr) return 0;
    int n = 0;
    for (UInt32 i = 0; i < size / sizeof(AudioDeviceID) && n < most; i++) {
        CardInfo *c = out + n; memset(c, 0, sizeof *c); c->id = ids[i];
        text(ids[i], kAudioObjectPropertyName, c->name, sizeof c->name); text(ids[i], kAudioDevicePropertyDeviceUID, c->uid, sizeof c->uid);
        c->ins = channels(ids[i], 1); c->outs = channels(ids[i], 2); c->rate = rate_of(ids[i]);
        c->speakers = speaks(ids[i], c->name);
        if (c->ins || c->outs) n++;
    }
    return n;
}
static Door *door_to(void *to) { Door *d = calloc(1, sizeof *d); if (d) atomic_store(&d->to, to); return d; }
static void *door_in(Door *d) { atomic_fetch_add(&d->inside, 1); return atomic_load(&d->to); }
static void door_out(Door *d) { atomic_fetch_sub(&d->inside, 1); }
static void door_close(Door *d) { atomic_store(&d->to, NULL); while (atomic_load(&d->inside)) usleep(100); }
static OSStatus cards_moved(AudioObjectID id, UInt32 n, const AudioObjectPropertyAddress *a, void *ref) { (void)id; (void)n; (void)a; _Atomic int *moved = door_in(ref); if (moved) atomic_store(moved, 1); door_out(ref); return noErr; }
Door *cards_watch(_Atomic int *moved) { AudioObjectPropertyAddress a = at(kAudioHardwarePropertyDevices, 0); Door *d = door_to(moved); if (d) AudioObjectAddPropertyListener(kAudioObjectSystemObject, &a, cards_moved, d); return d; }
void cards_unwatch(Door *d) { if (!d) return; AudioObjectPropertyAddress a = at(kAudioHardwarePropertyDevices, 0); AudioObjectRemovePropertyListener(kAudioObjectSystemObject, &a, cards_moved, d); door_close(d); }
static void higher(_Atomic float *p, float x) { if (x > atomic_load_explicit(p, memory_order_relaxed)) atomic_store_explicit(p, x, memory_order_relaxed); }
uint32_t card_signals(const float *tops, int n) {
    float most = 0; uint32_t which = 0; for (int i = 0; i < n; i++) if (tops[i] > most) most = tops[i];
    for (int i = 0; i < n && i < 16; i++) if (tops[i] > 0.00316f && tops[i] >= 0.1f * most) which |= 1u << i;
    return which;
}
static void pick(Card *c, const AudioBufferList *b, uint32_t n) {
    int chosen = c->in_channel;
    {
        memset(c->mono, 0, n * 4); int first = 0;
        for (UInt32 i = 0; b && i < b->mNumberBuffers; i++) { int m = (int)b->mBuffers[i].mNumberChannels; const float *x = b->mBuffers[i].mData;
            if (x && b->mBuffers[i].mDataByteSize >= n * (uint32_t)m * 4) for (int k = 0; k < m; k++) { int own = first + k; if (own >= 16 && own != chosen) continue; float most = 0; for (uint32_t j = 0; j < n; j++) { float s = x[j * (uint32_t)m + (uint32_t)k]; if (fabsf(s) > most) most = fabsf(s); if (own == chosen) c->mono[j] = s; } if (own < 16) higher(&c->tops[own], most); }
            first += m; }
    }
}
static void came(Card *c, const AudioBufferList *b, uint32_t n, double when, double time, double way) {
    int chosen = c->in_channel; pick(c, b, n);
    // Once the device has changed, what it gives is no longer sure to be the same thing: the take ends there.
    // `time` or `way` NAN: the card did not say. A take begins only where both are known; later a missing time, or a count that goes back, is a gap.
    if (!c->begun && isfinite(time) && isfinite(way)) { c->begun = 1; c->first_time = time; c->next = 0; }
    if (c->begun) {
        // How much a count that begins anew has left out nobody knows. It counts as a second, which ends a take: a small gap would not.
        // A block without its count is left out: the next one that has it shows the gap, as long as it was, and all after it lie where they belong.
        int counted = isfinite(time); double since = counted ? time - c->first_time : 0; uint64_t frame = since > -0.5 && since < 9e15 ? (uint64_t)llround(since) : 0;
        if (!counted) atomic_fetch_add(&c->odd, 1);
        else if (since <= -0.5 || since >= 9e15 || frame < c->next) { frame = c->next + (uint64_t)c->rate_in; c->first_time = time - (double)frame; atomic_fetch_add(&c->odd, 1); }
        if (isfinite(way)) c->last_way = way;
        if (counted) c->next = frame + n;
        if (counted && c->dry && chosen >= 0 && !atomic_load_explicit(&c->gone, memory_order_acquire)) c->dry(c->dry_to, c->mono, n, frame, live_song_place(c->live), c->last_way);
    } else atomic_fetch_add(&c->odd, 1);
    c->live->in_first = atomic_load_explicit(&c->live->came, memory_order_relaxed); if (isfinite(way)) c->live->way = way;
    live_in(c->live, c->mono, n, when);
}
// The second of a block's first frame. `count`: the device's own, or NAN; `host`: the time it says, or NAN.
static double ticks(Clock *k, double rate, double count, double host, uint32_t n) {
    if (!k->seen) { if (!isfinite(host)) return NAN; k->at = k->first = host; k->next = isfinite(count) ? count : 0; }
    if (!isfinite(count)) count = k->next;
    double due = k->at + (count - k->next) / rate;
    if (fabs(count - k->next) < 0.5) count = k->next;    // a hair off is no new count
    if (count < k->next || count > k->next + 10 * rate) {
        // A count that begins anew says nothing of what was between; only the time does.
        due = isfinite(host) ? host : k->at; k->left += fmax(0, due - k->at); k->alike = 0; k->since = NAN;
    } else k->left += (count - k->next) / rate;
    if (isfinite(host)) {
        const double off = host - due;
        if (fabs(off) <= 0.005) { k->alike = 0; due += fmin(fmax(1.0 / (k->seen + 1), n / rate), 1) * off; }    // later it takes a second to follow
        else {
            // One wrong time is none. Five that say the same to within 0.3 ms are a step, or, where times are rough, eight
            // for a twentieth of a second. Until then the count goes on.
            if (k->alike && fabs(off - k->off) < 0.0025) { k->alike++; k->spread = fmax(k->spread, fabs(off - k->off)); k->off += (off - k->off) / k->alike; } else { k->alike = 1; k->off = off; k->spread = 0; }
            if ((k->alike >= 5 && k->spread < 0.0003) || (k->alike >= 8 && k->alike * (double)n >= 0.05 * rate)) { due += k->off; k->step += k->off; k->alike = 0; }
        }
    }
    if (k->seen < 0xffffffffu) k->seen++;
    // For how fast the crystals run, beside a take: all that has gone by since five seconds after the beginning, when nothing is left of its rough times.
    const double all = count + k->step * rate;
    // A count that begins anew has to run for five seconds again, and then all is added to what was measured before; until then that stands.
    if (!isfinite(k->since)) { k->since = 0; k->first = due; }
    else if (k->since == 0) { if (due - k->first >= 5) { k->since = due - atomic_load_explicit(&k->time, memory_order_relaxed); k->from = all - atomic_load_explicit(&k->frames, memory_order_relaxed); } }
    else { uint32_t s = atomic_load_explicit(&k->told, memory_order_relaxed); atomic_store(&k->told, s + 1); atomic_store(&k->frames, all - k->from); atomic_store(&k->time, due - k->since); atomic_store(&k->told, s + 2); }
    k->next = count + n; k->at = due + n / rate; return due;
}
static int settled(const Clock *k, double rate, uint32_t block) { return k->seen >= 16 && k->seen * (double)block >= 0.5 * rate; }
// Two devices: what was sung at the second `at` (at the microphone) belongs to which frame of the song? Counted `way` later, as DryOut wants it.
static double song_at(Card *c, double at) {
    // Being written just now, and its thread is held up: the last one is as good.
    for (int tries = 0; tries < 1000; tries++) {
        uint32_t is = atomic_load(&c->said); double s = atomic_load(&c->said_song), t = atomic_load(&c->said_at), d = atomic_load(&c->said_stood);
        if (!(is & 1) && atomic_load(&c->said) == is) { if (is) { c->has_song = s; c->has_at = t; c->has_stood = d; c->has = 1; } break; }
    }
    if (!c->has) return NAN;
    if (!c->agreed) { c->way = c->has_at - at; c->agreed = 1; }
    return c->has_song + (at + c->way - c->has_at) * 48000;
}
static void came_alone(Card *c, const AudioBufferList *b, uint32_t n, double host, double count) {
    pick(c, b, n);
    const double at = ticks(&c->by_in, c->rate_in, count, host, n) - c->ms_in / 1000, per = 48000 / c->rate_in;
    double song = settled(&c->by_in, c->rate_in, n) ? song_at(c, at) : NAN;
    live_tells(c->live, isfinite(song) ? song - c->way * 48000 : NAN);
    if (isfinite(song) && !isfinite(count) && c->begun) atomic_fetch_add(&c->odd, 1);
    else if (isfinite(song) && (c->begun || isfinite(count))) {
        // By how much the input lies behind the song since both ran, by steps alone: rough times move nothing. More: something of the input is missing,
        // a hole. Less: the song stood, and what was sung meanwhile belongs to nothing.
        const double apart = c->by_in.step - c->has_stood; uint32_t skip = 0;
        if (!c->begun) { c->begun = 1; c->first_time = count; c->next = 0; c->extra = 0; c->apart = apart; c->song_next = song; }
        const double steps = round((apart - c->apart) * c->rate_in);
        if (steps > 0) { c->extra += steps; c->apart += steps / c->rate_in; }
        else if (steps < 0) { skip = -steps < n ? (uint32_t)-steps : n; c->apart -= skip / c->rate_in; }
        double since = count + c->extra - c->first_time; uint64_t frame = since > -0.5 && since < 9e15 ? (uint64_t)llround(since) : 0;
        if (since <= -0.5 || since >= 9e15 || frame < c->next) { frame = c->next + (uint64_t)c->rate_in; c->first_time = count + c->extra - (double)frame; atomic_fetch_add(&c->odd, 1); }
        // Holes go on in the song as long as they are. Else it follows the times slowly, so that each block begins where the last one ended.
        double due = c->song_next + (double)(frame - c->next) * per; const double off = song + fmax(0, -steps) * per - due;    // what is still to be left out does not count as off
        due += fabs(off) > 4800 ? off : fmax(-0.4 * per, fmin(0.4 * per, off));
        c->next = frame + n; c->last_way = c->way;
        if (skip < n && c->dry && c->in_channel >= 0 && !atomic_load_explicit(&c->gone, memory_order_acquire)) c->dry(c->dry_to, c->mono + skip, n - skip, frame + skip, due, c->way);
        c->song_next = due + (n - skip) * per;
    }
    live_in(c->live, c->mono, n, at);
}
static void leaves(Card *c, AudioBufferList *b, uint32_t n, double when) {
    // Pulled headphones may leave the loudspeaker on: silence at once, and not when the window finds the time.
    if (atomic_load_explicit(&c->gone, memory_order_acquire)) live_leave(c->live);
    live_out(c->live, c->l, c->r, n, when);
    int first = 0;
    for (UInt32 i = 0; i < b->mNumberBuffers; i++) {
        int m = (int)b->mBuffers[i].mNumberChannels; float *y = b->mBuffers[i].mData;
        if (y) { memset(y, 0, b->mBuffers[i].mDataByteSize);
            if (b->mBuffers[i].mDataByteSize >= n * (uint32_t)m * 4) for (int k = 0; k < m; k++) { const float *s = first + k == c->out_channel ? c->l : first + k == c->out_channel + 1 ? c->r : NULL; if (s) for (uint32_t j = 0; j < n; j++) y[j * (uint32_t)m + (uint32_t)k] = s[j]; } }
        first += m;
    }
}
static uint32_t frames(const AudioBufferList *b) { return b && b->mNumberBuffers && b->mBuffers[0].mNumberChannels ? b->mBuffers[0].mDataByteSize / (4 * b->mBuffers[0].mNumberChannels) : 0; }
static void took(Card *c, uint64_t from, uint32_t n, double rate) { double d = seconds(mach_absolute_time() - from), has = n / rate; if (d > has) atomic_fetch_add(&c->late, 1); if (d / has > atomic_load(&c->worst)) atomic_store(&c->worst, d / has); }

static OSStatus both(AudioObjectID id, const AudioTimeStamp *now, const AudioBufferList *in, const AudioTimeStamp *tin, AudioBufferList *out, const AudioTimeStamp *tout, void *ref) {
    (void)id; (void)now; Card *c = door_in(ref); uint64_t from = mach_absolute_time(); uint32_t n = frames(out);
    // Closed; or a block of another length than was agreed, for which nothing has the room.
    if (!c || n == 0 || n > c->block_out || frames(in) != n) { if (c) atomic_fetch_add(&c->odd, 1); for (UInt32 i = 0; i < out->mNumberBuffers; i++) if (out->mBuffers[i].mData) memset(out->mBuffers[i].mData, 0, out->mBuffers[i].mDataByteSize); door_out(ref); return noErr; }
    double b = seconds(tout->mHostTime), a = seconds(tin->mHostTime), way = c->memory ? c->memory_way : b + c->ms_out / 1000 - a + c->ms_in / 1000;
    // Only what the card says is valid counts, and nothing takes a second from the microphone to the ear.
    if (!c->memory && (!(tin->mFlags & tout->mFlags & kAudioTimeStampHostTimeValid) || b < a || b - a > 1)) { double t = seconds(from); if (c->begun) atomic_fetch_add(&c->odd, 1); way = NAN; a = t - n / c->rate_out; b = t + n / c->rate_out; } else atomic_store(&c->ms_way, 1000 * (b - a));
    // Of the time a block has, the chain gets what is left of seven tenths.
    if (c->live) c->live->began = from, c->live->until = from + (uint64_t)(0.7 * n / c->rate_out / seconds(1000000) * 1000000);
    came(c, in, n, a - c->ms_in / 1000, tin->mFlags & kAudioTimeStampSampleTimeValid ? tin->mSampleTime : NAN, way); leaves(c, out, n, b + c->ms_out / 1000);
    atomic_fetch_add(&c->blocks, 1); took(c, from, n, c->rate_out); door_out(ref);
    return noErr;
}
static void silence(AudioBufferList *b) { for (UInt32 i = 0; b && i < b->mNumberBuffers; i++) if (b->mBuffers[i].mData) memset(b->mBuffers[i].mData, 0, b->mBuffers[i].mDataByteSize); }
static double host_of(Card *c, const AudioTimeStamp *t) { if (t->mFlags & kAudioTimeStampHostTimeValid) return seconds(t->mHostTime); atomic_fetch_add(&c->odd, 1); return NAN; }
static double count_of(const AudioTimeStamp *t) { return t->mFlags & kAudioTimeStampSampleTimeValid ? t->mSampleTime : NAN; }
static OSStatus only_in(AudioObjectID id, const AudioTimeStamp *now, const AudioBufferList *in, const AudioTimeStamp *tin, AudioBufferList *out, const AudioTimeStamp *tout, void *ref) {
    (void)id; (void)now; (void)tout; Card *c = door_in(ref); uint32_t n = frames(in); silence(out);
    if (!c || n == 0 || n > c->block_in) { if (c) atomic_fetch_add(&c->odd, 1); door_out(ref); return noErr; }
    came_alone(c, in, n, host_of(c, tin), count_of(tin)); atomic_fetch_add(&c->blocks_in, 1); door_out(ref);
    return noErr;
}
static OSStatus only_out(AudioObjectID id, const AudioTimeStamp *now, const AudioBufferList *in, const AudioTimeStamp *tin, AudioBufferList *out, const AudioTimeStamp *tout, void *ref) {
    (void)id; (void)now; (void)in; (void)tin; Card *c = door_in(ref); uint64_t from = mach_absolute_time(); uint32_t n = frames(out);
    if (!c || n == 0 || n > c->block_out) { if (c) atomic_fetch_add(&c->odd, 1); silence(out); door_out(ref); return noErr; }
    c->live->began = from; c->live->until = from + (uint64_t)(0.7 * n / c->rate_out / seconds(1000000) * 1000000);
    const double at = ticks(&c->by_out, c->rate_out, count_of(tout), host_of(c, tout), n) + c->ms_out / 1000;
    if (settled(&c->by_out, c->rate_out, n)) {
        uint32_t s = atomic_load_explicit(&c->said, memory_order_relaxed); atomic_store(&c->said, s + 1);
        atomic_store(&c->said_song, live_song_place(c->live)); atomic_store(&c->said_at, at); atomic_store(&c->said_stood, c->by_out.step + c->by_out.left); atomic_store(&c->said, s + 2);
    }
    leaves(c, out, n, at); atomic_fetch_add(&c->blocks, 1); took(c, from, n, c->rate_out); door_out(ref);
    return noErr;
}
static OSStatus changed(AudioObjectID id, UInt32 n, const AudioObjectPropertyAddress *a, void *ref) { (void)id; (void)n; (void)a; Card *c = door_in(ref); if (c) atomic_store(&c->gone, 1); door_out(ref); return noErr; }
// What was asked for is remembered, so that exactly that is taken back, also when the device is gone and answers nothing any more.
static int ear(Card *c, AudioDeviceID id, AudioObjectPropertyAddress a) { if (AudioObjectAddPropertyListener(id, &a, changed, atomic_load(&c->door)) != noErr) return 0; c->ears[c->many_ears].id = id; c->ears[c->many_ears++].a = a; return 1; }
static int watch(Card *c, AudioDeviceID id) {
    if (!ear(c, id, at(kAudioDevicePropertyNominalSampleRate, 0)) || !ear(c, id, at(kAudioDevicePropertyDeviceIsAlive, 0))) return 0;
    // Headphones pulled out of the Mac's own jack: the same card goes on, but now through the loudspeaker.
    AudioObjectPropertyAddress a = at(kAudioDevicePropertyDataSource, 2); return id != c->out || !AudioObjectHasProperty(id, &a) || ear(c, id, a);
}
static uint32_t wish(AudioDeviceID id, uint32_t block) {
    AudioValueRange r; if (get(id, kAudioDevicePropertyBufferFrameSizeRange, 0, &r, sizeof r)) { if (block < r.mMinimum) block = (uint32_t)r.mMinimum; if (block > r.mMaximum) block = (uint32_t)r.mMaximum; }
    AudioObjectPropertyAddress a = at(kAudioDevicePropertyBufferFrameSize, 0); AudioObjectSetPropertyData(id, &a, 0, NULL, 4, &block);
    return number(id, kAudioDevicePropertyBufferFrameSize, 0);
}
// What the card says it adds itself: the device and its first stream.
static double own_ms(AudioDeviceID id, int scope, double rate) {
    AudioObjectPropertyAddress a = at(kAudioDevicePropertyStreams, scope); AudioStreamID s[32]; UInt32 size = sizeof s; uint32_t more = 0;
    if (AudioObjectGetPropertyData(id, &a, 0, NULL, &size, s) == noErr && size >= sizeof(AudioStreamID)) more = number(s[0], kAudioStreamPropertyLatency, 0);
    return 1000 * (number(id, kAudioDevicePropertyLatency, scope) + more) / rate;
}
#define NO(...) do { snprintf(c->why, sizeof c->why, __VA_ARGS__); card_stop(c); return 0; } while (0)
static void clear(Card *c) {
    c->why[0] = 0; c->aloud = 0; c->begun = 0; c->next = 0; c->last_way = 0; c->many_ears = 0; c->turns = c->turns_in = 0; c->pair = 0; c->agreed = c->has = 0; c->extra = c->apart = 0; c->way = c->song_next = 0; memset(&c->by_in, 0, sizeof c->by_in); memset(&c->by_out, 0, sizeof c->by_out); atomic_store(&c->said, 0); atomic_store(&c->blocks_in, 0); c->ms_in = c->ms_out = 0; for (int i = 0; i < 16; i++) atomic_store(&c->tops[i], 0);
    atomic_store(&c->gone, 0); atomic_store(&c->blocks, 0); atomic_store(&c->late, 0); atomic_store(&c->worst, 0); atomic_store(&c->odd, 0); atomic_store(&c->ms_way, 0);
}
// For live.c: how long a block of either is at most, in frames of the headphones.
static uint32_t longest(const Card *c) { return (uint32_t)ceil(fmax(c->block_out, c->block_in * c->rate_out / c->rate_in)); }
static int makes_live(Card *c, uint32_t block, SongFill fill, uint64_t side, uint64_t desk) {
    c->live = live_new(c->rate_in, c->rate_out, block, c->pair);
    if (c->live) { c->live->never = c->aloud; atomic_store(&c->live->hears, WAY_OFF); c->live->where = c->where; c->live->chain_at = c->chain_at; c->live->chain_after = c->chain_after; c->live->chain_turn = c->chain_turn; }
    if (!c->live || (fill && !live_song(c->live, fill, side, desk))) return 0;
    if (c->guitar) { c->live->even_for = 40; c->live->even_by = 1.6; c->live->patient = 1; }
    return 1;
}
static int opens_card(Card *c, int how, AudioDeviceID in, AudioDeviceID out, int in_channel, int out_channel, uint32_t block, SongFill fill, uint64_t side, uint64_t desk) {
    const int aloud = how == ALOUD;
    if (c->live) { snprintf(c->why, sizeof c->why, "It is running already."); return 0; }
    seconds(1); clear(c); atomic_store(&c->door, door_to(c)); c->memory = 0; c->aloud = aloud; c->in_channel = in_channel; c->out_channel = out_channel; char name[128];
    if (!atomic_load(&c->door)) NO("There is no memory left.");
    if (!in || !out) NO("No device is chosen.");
    c->pair = in != out;
    c->ins = channels(in, 1); if (c->ins < 1) NO("This device has no input, or it is not there any more.");
    if (in_channel >= c->ins) NO("This input is not there any more.");
    if (c->ins > 16) c->ins = 16;
    if (out_channel < 0 || channels(out, 2) <= out_channel) NO("This device has no way out for %s, or it is not there any more.", aloud ? "the song" : "headphones");
    text(out, kAudioObjectPropertyName, name, sizeof name); const int was = speaks(out, name); const uint32_t was_to = number(out, kAudioDevicePropertyDataSource, 2);
    c->in = in; c->out = out;
    // From here on a change is noticed, so it cannot fall between the question and the start.
    if (!watch(c, out) || (c->pair && !watch(c, in))) NO("The Mac would not tell when this device is unplugged or changed, so it is not opened.");
    // Asked before and after the listeners are on, and the stricter answer counts: the Mac may leave one question unanswered while a device comes or goes.
    text(out, kAudioObjectPropertyName, name, sizeof name); const int now = speaks(out, name);
    int is = was == 2 || now == 2 ? 2 : was == 1 || now == 1 ? 1 : 3, plug = 0; const uint32_t to = number(out, kAudioDevicePropertyDataSource, 2);
    for (int i = 0; i < c->many_ears; i++) plug |= c->ears[i].id == out && c->ears[i].a.mSelector == kAudioDevicePropertyDataSource;
    if (!aloud && !plug && (to || was_to)) NO("The Mac would not tell when the headphones are pulled out, so they are not opened.");
    if (is == 2) NO("This device is joined out of several, or made by a program, so nobody can see whether it ends in a loudspeaker. Please choose the interface itself.");
    if (is == 3 && how == PLAIN) NO("The Mac cannot say for sure whether these are headphones or a loudspeaker. Hearing yourself needs headphones, so please say which.");
    if (is == 1 && !aloud) NO("This is a loudspeaker. Hearing yourself needs headphones, or it howls.");
    c->rate_in = rate_of(in); c->rate_out = rate_of(out); c->block_out = wish(out, block); c->block_in = c->pair ? wish(in, block) : c->block_out;
    if (!(c->rate_in > 0) || !(c->rate_out > 0) || c->block_in > 2048 || c->block_out > 2048 || !makes_live(c, c->pair ? longest(c) : c->block_out, fill, side, desk)) {
        if (c->pair) NO("These rates or blocks do not work: %.0f Hz, %u frames in, %.0f Hz, %u frames out.", c->rate_in, c->block_in, c->rate_out, c->block_out);
        NO("This rate or block does not work: %.0f Hz, %u frames.", c->rate_out, c->block_out);
    }
    c->ms_in = own_ms(in, 1, c->rate_in); c->ms_out = own_ms(out, 2, c->rate_out);
    OSStatus e; const AudioDeviceID id = out;
    if (c->pair) {
        if ((e = AudioDeviceCreateIOProcID(in, only_in, atomic_load(&c->door), &c->p_in)) || (e = AudioDeviceStart(in, c->p_in))) NO("The device of the input does not start (%d).", (int)e);
        if ((e = AudioDeviceCreateIOProcID(out, only_out, atomic_load(&c->door), &c->p_out)) || (e = AudioDeviceStart(out, c->p_out))) NO("The device of the %s does not start (%d).", aloud ? "loudspeaker" : "headphones", (int)e);
        return 1;
    }
    if ((e = AudioDeviceCreateIOProcID(id, both, atomic_load(&c->door), &c->p_out)) || (e = AudioDeviceStart(id, c->p_out))) NO("The device does not start (%d).", (int)e);
    return 1;
}
int card_start(Card *c, AudioDeviceID in, AudioDeviceID out, int in_channel, int out_channel, uint32_t block, SongFill fill, uint64_t side, uint64_t desk) { return opens_card(c, PLAIN, in, out, in_channel, out_channel, block, fill, side, desk); }
int card_start_headphones(Card *c, AudioDeviceID in, AudioDeviceID out, int in_channel, int out_channel, uint32_t block, SongFill fill, uint64_t side, uint64_t desk) { return opens_card(c, SAID, in, out, in_channel, out_channel, block, fill, side, desk); }
int card_start_speakers(Card *c, AudioDeviceID in, AudioDeviceID out, int in_channel, int out_channel, uint32_t block, SongFill fill, uint64_t side, uint64_t desk) { return opens_card(c, ALOUD, in, out, in_channel, out_channel, block, fill, side, desk); }
int card_memory(Card *c, int aloud, double rate, int inputs, int in_channel, uint32_t block, double way, SongFill fill, uint64_t side, uint64_t desk) {
    if (c->live) { snprintf(c->why, sizeof c->why, "It is running already."); return 0; }
    seconds(1); clear(c); atomic_store(&c->door, door_to(c)); c->memory = 1; c->aloud = aloud; c->memory_way = way; c->in = c->out = 0; c->in_channel = in_channel; c->out_channel = 0; c->ins = inputs;
    if (!atomic_load(&c->door)) NO("There is no memory left.");
    if (inputs < 1 || inputs > 16 || in_channel >= inputs) NO("This input is not there any more.");
    c->rate_in = c->rate_out = rate; c->block_in = c->block_out = block;
    if (!makes_live(c, block, fill, side, desk)) NO("This rate or block does not work: %.0f Hz, %u frames.", rate, block);
    return 1;
}
int card_memory_pair(Card *c, int aloud, double rate_in, double rate_out, int inputs, int in_channel, uint32_t block_in, uint32_t block_out, double way_in, double way_out, SongFill fill, uint64_t side, uint64_t desk) {
    if (c->live) { snprintf(c->why, sizeof c->why, "It is running already."); return 0; }
    seconds(1); clear(c); atomic_store(&c->door, door_to(c)); c->memory = 1; c->aloud = aloud; c->pair = 1; c->in = c->out = 0; c->in_channel = in_channel; c->out_channel = 0; c->ins = inputs;
    if (!atomic_load(&c->door)) NO("There is no memory left.");
    if (inputs < 1 || inputs > 16 || in_channel >= inputs) NO("This input is not there any more.");
    c->rate_in = rate_in; c->rate_out = rate_out; c->block_in = block_in; c->block_out = block_out; c->ms_in = 1000 * way_in; c->ms_out = 1000 * way_out;
    if (!(rate_in > 0) || !(rate_out > 0) || block_in < 8 || block_out < 8 || block_in > 2048 || block_out > 2048 || !makes_live(c, longest(c), fill, side, desk)) NO("These rates or blocks do not work: %.0f Hz, %u frames in, %.0f Hz, %u frames out.", rate_in, block_in, rate_out, block_out);
    return 1;
}
static AudioTimeStamp stamp(uint64_t *turns, uint32_t left_out, double at) {
    const int counts = left_out != NO_COUNT, timed = isfinite(at); if (counts) *turns += left_out;
    return (AudioTimeStamp){ .mSampleTime = (double)*turns, .mHostTime = timed ? (uint64_t)llround(at / tick) : 0, .mFlags = (counts ? kAudioTimeStampSampleTimeValid : 0) | (timed ? kAudioTimeStampHostTimeValid : 0) };
}
int card_turn_in(Card *c, const float *x, uint32_t left_out, double at) {
    Door *d = atomic_load(&c->door); if (!d) return 0;
    if (!door_in(d) || !c->memory || !c->pair) { door_out(d); return 0; }
    static const float none[2048 * 16]; uint32_t n = c->block_in; AudioTimeStamp t = stamp(&c->turns_in, left_out, at);
    AudioBufferList in = { 1, { { (UInt32)c->ins, (UInt32)(n * (uint32_t)c->ins * 4), (void *)(uintptr_t)(x ? x : none) } } };
    only_in(0, &t, &in, &t, NULL, NULL, d); c->turns_in += n; door_out(d); return 1;
}
int card_turn_out(Card *c, float *out, uint32_t left_out, double at) {
    Door *d = atomic_load(&c->door); if (!d) return 0;
    if (!door_in(d) || !c->memory || !c->pair) { door_out(d); return 0; }
    uint32_t n = c->block_out; AudioTimeStamp t = stamp(&c->turns, left_out, at); AudioBufferList to = { 1, { { 2, n * 8, out } } };
    only_out(0, &t, NULL, NULL, &to, &t, d); c->turns += n; door_out(d); return 1;
}
int card_turn(Card *c, const float *x, float *out, uint32_t left_out) {
    Door *d = atomic_load(&c->door); if (!d) return 0;
    if (!door_in(d) || !c->memory || c->pair) { door_out(d); return 0; }
    static const float none[2048 * 16]; uint32_t n = c->block_out; const int counts = left_out != NO_COUNT; if (counts) c->turns += left_out;
    AudioBufferList in = { 1, { { (UInt32)c->ins, (UInt32)(n * (uint32_t)c->ins * 4), (void *)(uintptr_t)(x ? x : none) } } }, to = { 1, { { 2, n * 8, out } } };
    AudioTimeStamp t = { .mSampleTime = (double)c->turns, .mHostTime = mach_absolute_time(), .mFlags = (counts ? kAudioTimeStampSampleTimeValid : 0) | kAudioTimeStampHostTimeValid };
    both(0, &t, &in, &t, &to, &t, d); c->turns += n; door_out(d); return 1;
}
// The part for which the Mac may keep one waiting: a card that stands still may not answer. From any thread.
void card_quiet(Card *c) {
    // Out softly, if the card still runs.
    if (c->live && c->p_out && !atomic_load(&c->gone)) { live_leave(c->live); for (int i = 0; i < 100 && !atomic_load(&c->live->left); i++) usleep(1000); usleep(5000); }
    if (c->p_in) { AudioDeviceStop(c->in, c->p_in); AudioDeviceDestroyIOProcID(c->in, c->p_in); c->p_in = NULL; }
    if (c->p_out) { AudioDeviceStop(c->out, c->p_out); AudioDeviceDestroyIOProcID(c->out, c->p_out); c->p_out = NULL; }
    while (c->many_ears) { c->many_ears--; AudioObjectRemovePropertyListener(c->ears[c->many_ears].id, &c->ears[c->many_ears].a, changed, atomic_load(&c->door)); }
    c->in = c->out = 0;
}
void card_stop(Card *c) {
    card_quiet(c);
    // The Mac may have a call inside, or one on its way: only behind the closed door is it safe to put things away.
    Door *d = atomic_load(&c->door); if (d) door_close(d);
    live_free(c->live); c->live = NULL;
}
static int read_clock(const Clock *k, double *frames, double *time) {
    uint32_t s; int tries = 0; do { s = atomic_load(&k->told); *frames = atomic_load(&k->frames); *time = atomic_load(&k->time); } while (((s & 1) || atomic_load(&k->told) != s) && ++tries < 1000);
    return s && !(s & 1) && tries < 1000 && *time > 0;
}
int card_clocks(const Card *c, double *out) { double v[4] = { 0 }; const int good = c->live && c->pair && read_clock(&c->by_in, v, v + 1) && read_clock(&c->by_out, v + 2, v + 3); for (int i = 0; i < 4; i++) out[i] = good ? v[i] : 0; return good; }
double card_delay(const Card *c) {
    if (!c->live) return 0;
    // Nobody gives one time for both of two devices: a block of each, and what lies between them.
    if (c->pair) return c->ms_in + c->ms_out + 1000 * (c->block_in / c->rate_in + c->block_out / c->rate_out + live_late(c->live) / c->rate_out) + (c->memory ? 0 : 1000 * number(c->in, kAudioDevicePropertySafetyOffset, 1) / c->rate_in + 1000 * number(c->out, kAudioDevicePropertySafetyOffset, 2) / c->rate_out);
    if (c->memory) return 1000 * (c->memory_way + live_late(c->live) / c->rate_out);
    double way = atomic_load(&c->ms_way);
    if (way <= 0) way = 1000 * 2 * c->block_out / c->rate_out + 1000 * (number(c->in, kAudioDevicePropertySafetyOffset, 1) + number(c->out, kAudioDevicePropertySafetyOffset, 2)) / c->rate_out;
    return c->ms_in + way + 1000 * live_late(c->live) / c->rate_out + c->ms_out;
}
