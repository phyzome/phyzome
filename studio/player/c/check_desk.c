// The desk's own card against a made-up CoreAudio: no device is opened and nothing is heard.
//   clang -std=gnu11 -g -O1 -fsanitize=address player/c/check_desk.c -framework AudioToolbox -framework CoreAudio -o FILE && FILE
//   the same with -fsanitize=thread
#include <AudioToolbox/AudioToolbox.h>
#include <CoreAudio/CoreAudio.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <unistd.h>

typedef struct { AURenderCallbackStruct cb; pthread_t t; _Atomic int runs; } Unit;
static _Atomic int slow_ms, gone, stands, starts_, open_units;
static AudioObjectPropertyListenerProc late_f;
static void *late_ref;

static void *f_calls(void *ref) {
    Unit *u = ref;
    double frame = 0;
    while (atomic_load(&u->runs)) {
        if (!atomic_load(&stands)) {
            float x[128];
            AudioBufferList io = { 1, { { 2, sizeof x, x } } };
            AudioTimeStamp when = { .mSampleTime = frame, .mFlags = kAudioTimeStampSampleTimeValid };
            AudioUnitRenderActionFlags flags = 0;
            u->cb.inputProc(u->cb.inputProcRefCon, &flags, &when, 0, 64, &io);
            frame += 64;
        }
        usleep(1000);
    }
    return NULL;
}
static AudioComponent f_find(AudioComponent c, const AudioComponentDescription *d) { (void)c; (void)d; return (AudioComponent)&gone; }
static OSStatus f_new(AudioComponent c, AudioComponentInstance *u) { (void)c; *u = (AudioComponentInstance)calloc(1, sizeof(Unit)); atomic_fetch_add(&open_units, 1); return noErr; }
static OSStatus f_set(AudioUnit a, AudioUnitPropertyID p, AudioUnitScope s, AudioUnitElement e, const void *x, UInt32 n) { (void)s; (void)e; if (p == kAudioUnitProperty_SetRenderCallback) memcpy(&((Unit *)a)->cb, x, n); return noErr; }
static OSStatus f_get(AudioUnit a, AudioUnitPropertyID p, AudioUnitScope s, AudioUnitElement e, void *x, UInt32 *n) { (void)a; (void)p; (void)s; (void)e; (void)n; *(AudioDeviceID *)x = 7; return noErr; }
static OSStatus f_init(AudioUnit a) { (void)a; return noErr; }
static OSStatus f_start(AudioUnit a) {
    Unit *u = (Unit *)a;
    atomic_fetch_add(&starts_, 1);
    usleep((useconds_t)atomic_load(&slow_ms) * 1000u);
    if (atomic_load(&gone)) return 'gone';
    atomic_store(&u->runs, 1);
    return pthread_create(&u->t, NULL, f_calls, u);
}
static OSStatus f_stop(AudioUnit a) { Unit *u = (Unit *)a; if (atomic_exchange(&u->runs, 0)) pthread_join(u->t, NULL); return noErr; }
static OSStatus f_dispose(AudioComponentInstance a) { free(a); atomic_fetch_sub(&open_units, 1); return noErr; }
static OSStatus f_add(AudioObjectID id, const AudioObjectPropertyAddress *a, AudioObjectPropertyListenerProc f, void *r) { (void)id; (void)a; late_f = f; late_ref = r; return noErr; }
static OSStatus f_remove(AudioObjectID id, const AudioObjectPropertyAddress *a, AudioObjectPropertyListenerProc f, void *r) { (void)id; (void)a; (void)f; (void)r; return noErr; }
#define AudioComponentFindNext f_find
#define AudioComponentInstanceNew f_new
#define AudioUnitSetProperty f_set
#define AudioUnitGetProperty f_get
#define AudioUnitInitialize f_init
#define AudioUnitUninitialize f_init
#define AudioOutputUnitStart f_start
#define AudioOutputUnitStop f_stop
#define AudioComponentInstanceDispose f_dispose
#define AudioObjectAddPropertyListener f_add
#define AudioObjectRemovePropertyListener f_remove
// stay.h reads the whole program page by page, also between its variables: that is meant, and not looked at here.
#define PZ_STAY
static size_t stays(const void *in, int lock) { (void)in; (void)lock; return 0; }
#include "desk.c"

static int wrong;
static void ok(int good, const char *what) { wrong += !good; printf("%s%s\n", good ? "ok     " : "WRONG  ", what); fflush(stdout); }
static void full(uint64_t side, uint64_t desk, float *out, size_t n) { (void)side; (void)desk; for (size_t i = 0; i < n; i++) out[i] = 0.5f; }
static uint64_t count(uint64_t desk, int k) { uint64_t c[21]; pz_desk_counts(desk, c, 21); return c[k]; }
static double ms(uint64_t since) { return (double)pz_desk_ago(since) / 1e6; }

int main(void) {
    uint64_t d = pz_desk_new();
    ok(pz_desk_start(d, 1, full, 48000, 64, 0) == 1, "it opens");
    late_f(7, 1, &OVERLOAD, late_ref);
    ok(count(d, 3) == 1, "an overload is counted");
    pz_desk_free(d);
    // The Mac was on its way with one more when the listener was taken away.
    late_f(7, 1, &OVERLOAD, late_ref);
    ok(1, "an overload that comes after the song was closed writes into nothing that was given back");
#ifndef BEFORE
    d = pz_desk_new();
    ok(count(d, 3) == 0, "and the next song does not count it");
    atomic_store(&slow_ms, 300);
    uint64_t t = pz_desk_now();
    double most = 0;
    int runs = 0;
    while (!runs && ms(t) < 3000) { uint64_t q = pz_desk_now(); runs = (int)pz_desk_opens(d, 1, full, 48000, 64, 0); if (ms(q) > most) most = ms(q); usleep(5000); }
    ok(runs && ms(t) >= 300 && most < 100, "a card that takes 300 ms opens, and nobody waits for it");
    usleep(50000);
    ok(count(d, 0) > 5 && count(d, 20) == 0 && count(d, 2) == 0 && !pz_desk_shut(d), "it calls, and its soft beginning is not counted as a fault");
    atomic_store(&slow_ms, 0);
    atomic_store(&stands, 1);
    usleep(20000);
    const uint64_t was = count(d, 0);
    atomic_store(&gone, 1);
    atomic_store(&starts_, 0);
    for (t = pz_desk_now(); ms(t) < 2200;) { if (pz_desk_opens(d, 1, full, 48000, 64, 0)) ok(0, "opened although it is gone"); usleep(5000); }
    ok(atomic_load(&starts_) == 4 && pz_desk_shut(d) && atomic_load(&open_units) == 0, "one that is gone is tried at once, after 1/4, 1/2 and 1 second, and nothing stays open");
    atomic_store(&stands, 0);
    atomic_store(&gone, 0);
    for (runs = 0, t = pz_desk_now(); !runs && ms(t) < 3000;) { runs = (int)pz_desk_opens(d, 1, full, 48000, 64, 0); usleep(5000); }
    usleep(50000);
    ok(runs && count(d, 0) > was + 5 && atomic_load(&open_units) == 1, "it is back, and one card is open");
    atomic_store(&slow_ms, 200);
    pz_desk_stop(d);
    (void)pz_desk_opens(d, 1, full, 48000, 64, 0);
    pz_desk_free(d);
    ok(atomic_load(&open_units) == 0, "closed while it is being opened: it is waited for, and nothing stays open");
#endif
    if (wrong) printf("%d wrong\n", wrong); else puts("ALL GOOD");
    return wrong > 0;
}
