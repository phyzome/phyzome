// A device for the input and another for the headphones, each with its own crystal, rate, block and thread. Made-up sound and a made-up CoreAudio: no device is opened.
#include <CoreAudio/CoreAudio.h>
static OSStatus f_size(AudioObjectID, const AudioObjectPropertyAddress *, UInt32, const void *, UInt32 *);
static OSStatus f_get(AudioObjectID, const AudioObjectPropertyAddress *, UInt32, const void *, UInt32 *, void *);
static OSStatus f_set(AudioObjectID, const AudioObjectPropertyAddress *, UInt32, const void *, UInt32, const void *);
static Boolean f_has(AudioObjectID, const AudioObjectPropertyAddress *);
static OSStatus f_add(AudioObjectID, const AudioObjectPropertyAddress *, AudioObjectPropertyListenerProc, void *);
static OSStatus f_remove(AudioObjectID, const AudioObjectPropertyAddress *, AudioObjectPropertyListenerProc, void *);
static OSStatus f_create(AudioObjectID, AudioDeviceIOProc, void *, AudioDeviceIOProcID *);
static OSStatus f_destroy(AudioObjectID, AudioDeviceIOProcID);
static OSStatus f_start(AudioObjectID, AudioDeviceIOProcID);
static OSStatus f_stop(AudioObjectID, AudioDeviceIOProcID);
#define AudioObjectGetPropertyDataSize f_size
#define AudioObjectGetPropertyData f_get
#define AudioObjectSetPropertyData f_set
#define AudioObjectHasProperty f_has
#define AudioObjectAddPropertyListener f_add
#define AudioObjectRemovePropertyListener f_remove
#define AudioDeviceCreateIOProcID f_create
#define AudioDeviceDestroyIOProcID f_destroy
#define AudioDeviceStart f_start
#define AudioDeviceStop f_stop
#include "card.c"
#include "studio.c"
#include <pthread.h>
_Bool voice_play(uint64_t h, const float *x, size_t n, float *l, size_t ln, float *r, size_t rn) { (void)h; (void)ln; (void)rn; memcpy(l, x, n * 4); memcpy(r, x, n * 4); return 1; }
_Bool voice_free(uint64_t h) { (void)h; return 1; }

static int fine, bad;
#define OK(good, ...) do { if (good) { fine++; printf("  ok   "); } else { bad++; printf("  FAIL "); } printf(__VA_ARGS__); puts(""); fflush(stdout); } while (0)

// ---- CoreAudio, made up: 21 a microphone by itself, 22 headphones by themselves, 23 a loudspeaker, 24 an interface with both, 25 joined out of several
typedef struct Dev { AudioObjectID id; const char *name, *uid; int ins, outs; uint32_t way, source; double rate; uint32_t block; int there; AudioDeviceIOProc f; void *ref; int runs; } Dev;
enum { DEVS = 5 };
static Dev devs[DEVS] = { { 21, "Microphone", "mic", 1, 0, 'usb ', 0, 44100, 128, 1 }, { 22, "Kopfhoerer", "ears", 0, 2, 'blue', 0, 48000, 512, 1 }, { 23, "Desk Speaker", "loud", 0, 2, 'usb ', 0, 48000, 64, 1 }, { 24, "Interface", "both", 2, 4, 'usb ', 0, 96000, 64, 1 }, { 25, "Joined", "many", 2, 2, 'grup', 0, 48000, 64, 1 } };
static struct { AudioObjectID id; AudioObjectPropertySelector what; AudioObjectPropertyListenerProc f; void *ref; } ears[32]; static int many_ears, wont, deaf;
static Dev *dev(AudioObjectID id) { for (int i = 0; i < DEVS; i++) if (devs[i].id == id && devs[i].there) return &devs[i]; return NULL; }
static UInt32 f_answer(AudioObjectID id, const AudioObjectPropertyAddress *a, void *to) {
    if (id == kAudioObjectSystemObject) { UInt32 n = 0; for (int i = 0; i < DEVS; i++) if (devs[i].there) { if (to) ((AudioObjectID *)to)[n] = devs[i].id; n++; } return n * 4; }
    Dev *d = dev(id); if (!d) return 0; int out = a->mScope == kAudioObjectPropertyScopeOutput; UInt32 v = 0;
    switch (a->mSelector) {
        case kAudioObjectPropertyName: case kAudioDevicePropertyDeviceUID: if (to) *(CFStringRef *)to = CFStringCreateWithCString(NULL, a->mSelector == kAudioObjectPropertyName ? d->name : d->uid, kCFStringEncodingUTF8); return sizeof(CFStringRef);
        case kAudioDevicePropertyStreamConfiguration: if (to) *(AudioBufferList *)to = (AudioBufferList){ (out ? d->outs : d->ins) > 0, { { (UInt32)(out ? d->outs : d->ins), 0, NULL } } }; return sizeof(AudioBufferList);
        case kAudioDevicePropertyNominalSampleRate: if (to) *(Float64 *)to = d->rate; return 8;
        case kAudioDevicePropertyTransportType: v = d->way; break;
        case kAudioDevicePropertyBufferFrameSize: v = d->block; break;
        case kAudioDevicePropertyLatency: v = out ? 480 : 50; break;
        default: return 0;
    }
    if (to) memcpy(to, &v, 4); return 4;
}
static OSStatus f_size(AudioObjectID id, const AudioObjectPropertyAddress *a, UInt32 q, const void *p, UInt32 *n) { (void)q; (void)p; *n = f_answer(id, a, NULL); return *n ? noErr : 'who?'; }
static OSStatus f_get(AudioObjectID id, const AudioObjectPropertyAddress *a, UInt32 q, const void *p, UInt32 *n, void *to) { (void)q; (void)p; *n = f_answer(id, a, to); return *n ? noErr : 'who?'; }
static OSStatus f_set(AudioObjectID id, const AudioObjectPropertyAddress *a, UInt32 q, const void *p, UInt32 n, const void *x) { (void)id; (void)a; (void)q; (void)p; (void)n; (void)x; return noErr; }
static int mute_;    // the headphones have a source for their sound, and do not say which
static Boolean f_has(AudioObjectID id, const AudioObjectPropertyAddress *a) { return (mute_ && id == 22 && a->mSelector == kAudioDevicePropertyDataSource) || f_answer(id, a, NULL) > 0; }
static OSStatus f_add(AudioObjectID id, const AudioObjectPropertyAddress *a, AudioObjectPropertyListenerProc f, void *r) { if (deaf && many_ears + 1 >= deaf) return 'no  '; ears[many_ears].id = id; ears[many_ears].what = a->mSelector; ears[many_ears].f = f; ears[many_ears++].ref = r; return noErr; }
static OSStatus f_remove(AudioObjectID id, const AudioObjectPropertyAddress *a, AudioObjectPropertyListenerProc f, void *r) { for (int i = 0; i < many_ears; i++) if (ears[i].id == id && ears[i].what == a->mSelector && ears[i].f == f && ears[i].ref == r) { ears[i] = ears[--many_ears]; return noErr; } return 'no  '; }
static void tell(AudioObjectID id, AudioObjectPropertySelector what) { AudioObjectPropertyAddress a = { what, 0, 0 }; for (int i = 0; i < many_ears; i++) if (ears[i].id == id && ears[i].what == what) ears[i].f(id, 1, &a, ears[i].ref); }
static OSStatus f_create(AudioObjectID id, AudioDeviceIOProc f, void *r, AudioDeviceIOProcID *p) { Dev *d = dev(id); if (!d) return 'who?'; d->f = f; d->ref = r; *p = (AudioDeviceIOProcID)f; return noErr; }
static OSStatus f_destroy(AudioObjectID id, AudioDeviceIOProcID p) { (void)p; for (int i = 0; i < DEVS; i++) if (devs[i].id == id) devs[i].f = NULL; return noErr; }
static OSStatus f_start(AudioObjectID id, AudioDeviceIOProcID p) { (void)p; if (wont == (int)id) return 'busy'; Dev *d = dev(id); if (d) d->runs++; return noErr; }
static OSStatus f_stop(AudioObjectID id, AudioDeviceIOProcID p) { (void)p; for (int i = 0; i < DEVS; i++) if (devs[i].id == id && devs[i].runs) devs[i].runs--; return noErr; }
static int closed(void) { int n = many_ears; for (int i = 0; i < DEVS; i++) n += devs[i].runs + (devs[i].f != NULL); return n == 0; }

// ---- The song has a short click every CLICK frames. Whoever sings hears it, and claps exactly on it: what comes in is the same clicks, at the
// second they are at the ear. The recorder puts each frame where `frame`, `song` and `way` say; there the clap has to lie on its click.
enum { CLICK = 24000 };
static uint64_t h; static uint32_t dice = 1;
static double rnd(void) { dice = dice * 1664525u + 1013904223u; return (int32_t)dice / 2147483648.0; }
static uint64_t given;
static void fill(uint64_t side, uint64_t desk, float *out, size_t n) { (void)side; (void)desk;
    for (size_t i = 0; i < n / 2; i++, given++) { out[2 * i] = out[2 * i + 1] = 0; } }
static uint64_t gaps, frames_in, next_; static double last_song, worst, way_min, way_max, jump; static uint64_t first_;
static double clap_worst, clap_first, clap_last; static int claps; static double take_rate, first_song; static uint64_t given_out;
static void begins_take(double rate) { gaps = frames_in = next_ = 0; worst = jump = 0; way_min = 1e9; way_max = -1e9; clap_worst = 0; claps = 0; take_rate = rate; given_out = 0; clap_first = clap_last = 0; }
// A clap is one frame of 1 (and what is beside it): its place in the take is where it comes, counted as the recorder does: a jump of `frame` is filled with as much as the song went on.
static void dry(uint64_t to, const float *x, size_t n, uint64_t frame, double song, double way) { (void)to;
    const double per = 48000 / take_rate;
    if (!frames_in) { first_ = frame; first_song = song; given_out = 0; }
    else { if (frame != next_) { gaps++; double silent = round((song - last_song) / per); if (silent > 0) given_out += (uint64_t)fmin(silent, (double)(frame - next_)); } else jump = fmax(jump, fabs(song - last_song)); }
    way_min = fmin(way_min, way); way_max = fmax(way_max, way);
    for (size_t i = 0; i < n; i++) if (x[i] > 0.4f) { double place = first_song + ((double)(given_out + i) + (1 - x[i])) * per - way * 48000, off = place - round(place / CLICK) * CLICK; if (!claps++) clap_first = off; clap_last = off; clap_worst = fmax(clap_worst, fabs(off)); }
    frames_in += n; given_out += n; next_ = frame + n; last_song = song + n * per;
}

typedef struct Side { double rate, real, at, way, rough; uint32_t block; uint64_t n; double wrong, first; } Side;    // `real`: what its crystal really gives
// Runs both for `s` seconds in the order of their calls. The input is called when a block is full, the headphones two blocks before they need one.
// What the device says of a time: rough, once wrong if asked for, and off for the first half second.
static double says(Side *s) { double w = s->wrong; s->wrong = 0; return s->at + s->rough * rnd() + w + (s->n < 0.5 * s->rate ? s->first : 0); }
typedef struct Pair { Side in, out; double now; int skip_in, skip_out, stop_in, stop_out, stall_out, stall_in; double most, quiet; } Pair;
static float ox[4096], ix[4096]; static double ear_at[4096]; static int64_t ears_n;
static void runs(Pair *p, double s) {
    const double until = p->now + s;
    for (;;) {
        double ti = p->in.at + (p->in.block) / p->in.real, to = p->out.at - 2 * p->out.block / p->out.real;    // when they are called
        double t = fmin(ti, to); if (t >= until) break;
        if (ti <= to) {
            if (p->stall_in) { p->in.at += p->stall_in * p->in.block / p->in.real; p->stall_in = 0; continue; }
            if (p->skip_in) { p->in.at += p->in.block / p->in.real; p->in.n += p->in.block; if (!p->stop_in) { p->skip_in--; pz_input_turn_in(h, NULL, 0, p->in.block, p->in.at + p->in.rough * rnd()); goto on_in; } continue; }
            memset(ix, 0, sizeof ix);
            // Claps that were made at the microphone in this block: at the second the click was at the ear.
            for (int64_t k = ears_n - 1; k >= 0 && k > ears_n - 12; k--) { double at = (ear_at[k & 4095] + p->in.way * 0 - (p->in.at - p->in.way)) * p->in.real; if (at >= -1 && at < p->in.block) { int64_t i = (int64_t)floor(at) + 1; double part = i - at; if (i >= 0 && i < p->in.block) ix[i] = (float)(part > 0.5 ? part > 1 ? 1 : 1 : 1); } }
            if (!p->stop_in) pz_input_turn_in(h, ix, p->in.block, 0, says(&p->in));
        on_in: p->in.at += p->in.block / p->in.real; p->in.n += p->in.block;
        } else {
            if (p->stall_out) { p->out.at += p->stall_out * p->out.block / p->out.real; p->stall_out = 0; continue; }
            uint32_t left = 0; if (p->skip_out) { left = p->skip_out * p->out.block; p->out.at += left / p->out.real; p->skip_out = 0; }
            double from = (double)(p->out.n) * 48000 / p->out.rate, per = 48000 / p->out.rate;
            if (!p->stop_out) {
                pz_input_turn_out(h, ox, 2 * p->out.block, left, says(&p->out));
                for (double k = ceil(from / CLICK) * CLICK; k < from + p->out.block * per; k += CLICK) { ear_at[ears_n++ & 4095] = p->out.at + p->out.way + (k - from) / per / p->out.real; }
                for (uint32_t i = 0; i < 2 * p->out.block; i++) p->most = fmax(p->most, fabs(ox[i])); p->out.n += p->out.block;
            }
            p->out.at += p->out.block / p->out.real;
        }
    }
    p->now = until;
}
static Pair opens(double ri, double ro, uint32_t bi, uint32_t bo, double apart, double way_in, double way_out, double rough) {
    Pair p = { .in = { ri, ri * (1 + apart / 2), 100, way_in, rough, bi, 0 }, .out = { ro, ro * (1 - apart / 2), 100.0123, way_out, rough, bo, 0 }, .now = 100 };
    ears_n = 0; begins_take(ri);
    if (!pz_input_start_memory_two(h, ri, ro, 1, 0, bi, bo, way_in, way_out, 0, fill, 0, 0, dry, 0)) { uint8_t why[200] = { 0 }; pz_input_why(h, why, 199); printf("  %s\n", why); }
    return p;
}
static double looks(int k) { double v[36]; pz_input_look(h, v, 36); return v[k]; }
static double ms(double frames48) { return frames48 / 48; }

// ---- both calls from threads of their own, by the real clock
static _Atomic int going; static _Atomic int torn;
static void *in_thread(void *q) { (void)q; float x[128]; for (int i = 0; i < 128; i++) x[i] = 0.1f; while (atomic_load(&going)) { pz_input_turn_in(h, x, 128, 0, seconds(mach_absolute_time())); usleep(300); } return NULL; }
static void *out_thread(void *q) { (void)q; float y[128]; while (atomic_load(&going)) { pz_input_turn_out(h, y, 128, 0, seconds(mach_absolute_time()) + 0.003); usleep(200); } return NULL; }

// With an argument only the part with threads, for the thread checker: the rest is long there and has one thread.
int main(int argc, char **argv) {
    (void)argv; h = pz_input_new(); uint8_t why[200]; if (argc > 1) goto threads;
    puts("A CLAP ON THE CLICK, at every rate: where it lies in the take");
    static const double rates[6] = { 44100, 48000, 88200, 96000, 176400, 192000 };
    for (int a = 0; a < 6; a++) { double most = 0, song = 0; int many = 0, gap = 0, odd = 0, starts = 1; for (int b = 0; b < 6; b++) { Pair p = opens(rates[a], rates[b], 64, 128, 1e-4, 0.002, 0.012, 2e-5); if (!IN->card.live) { starts = 0; continue; } runs(&p, 20); most = fmax(most, clap_worst); many += claps; gap += (int)gaps; song = fmax(song, jump); odd += (int)looks(10); if (looks(12) != rates[a]) starts = 0; pz_input_stop(h); }
        OK(starts && many >= 6 * 36 && !gap && !odd && most < 0.0021 * 48000 * 1.0 && song < 1, "in at %.0f Hz, out at six rates, 100 millionths apart: %d claps, at most %.2f ms off after 20 s (the clocks alone make 2.0), %d gaps", rates[a], many, ms(most), gap); }
    static const uint32_t blocks[5][2] = { { 64, 64 }, { 32, 512 }, { 512, 32 }, { 480, 441 }, { 37, 1024 } };
    for (int b = 0; b < 5; b++) { Pair p = opens(48000, 48000, blocks[b][0], blocks[b][1], 0, 0.003, 0.2, 1e-4); runs(&p, 30); OK(claps > 50 && !gaps && ms(clap_worst) < 0.25 && way_max - way_min < 1e-12, "blocks of %u in and %u out, headphones 200 ms late, times rough by 0.1 ms: %d claps, at most %.2f ms off, the way %.1f ms all the time", blocks[b][0], blocks[b][1], claps, ms(clap_worst), 1000 * way_max); pz_input_stop(h); }

    puts("TEN MINUTES, 100 millionths apart");
    for (int sign = -1; sign <= 1; sign += 2) { Pair p = opens(48000, 44100, 64, 64, sign * 1e-4, 0.002, 0.004, 2e-5); pz_input_way(h, 2); pz_input_listen(h, 1); runs(&p, 600); double off = clap_last - clap_first, c[6]; const int read = pz_input_clocks(h, c, 6) == 1 && c[4] == 48000 && c[5] == 44100; const double longer = read ? (c[0] / c[1] / 48000) / (c[2] / c[3] / 44100) - 1 : 0; OK(read && fabs(longer - sign * 1e-4) < 1e-6 && !gaps && looks(9) <= 1 && fabs(fabs(ms(off)) - 60) < 1, "%s crystal of the input runs fast: %d claps, no gap in the take, %.0f gaps in what one hears; the last clap lies %.1f ms from where the first did (step 3b takes that out); by the clocks written beside it the take is %.1f millionths longer", sign > 0 ? "the" : "the headphones', and not the", claps, looks(9), ms(off), 1e6 * longer); pz_input_stop(h); }

    puts("ONE SIDE LEAVES SOMETHING OUT");
    for (int kind = 0; kind < 5; kind++) { static const char *what[5] = { "a block of the input", "three blocks of the headphones, by their count", "the headphones stand still for 11 ms and their count says nothing", "both", "the input stands still for 11 ms and its count says nothing" };
        Pair p = opens(48000, 48000, 64, 64, 0, 0.002, 0.004, 1e-5); runs(&p, 5); int before = claps; double was = clap_worst; if (kind == 0 || kind == 3) p.skip_in = 1; if (kind == 1 || kind == 3) p.skip_out = 3; if (kind == 2) p.stall_out = 8; if (kind == 4) p.stall_in = 8; runs(&p, 5);
        OK(before > 5 && claps > before + 5 && ms(was) < 0.1 && ms(clap_worst) < 0.25 && gaps >= 1 && gaps < 8, "%s: %d claps after it lie on their clicks as well, at most %.2f ms off, %llu gaps told", what[kind], claps - before, ms(clap_worst), (unsigned long long)gaps); pz_input_stop(h); }

    puts("TIMES THAT ARE WRONG OR ROUGH");
    { double most = 0; int right = 1; for (int side = 0; side < 2; side++) for (int k = 0; k < 6; k++) { static const double by[6] = { 0.006, -0.006, 0.02, -0.02, 0.3, -0.3 }; Pair p = opens(48000, 48000, 64, 64, 0, 0.002, 0.004, 1e-5); runs(&p, 5); uint64_t f = frames_in; if (side) p.out.wrong = by[k]; else p.in.wrong = by[k]; runs(&p, 5); most = fmax(most, clap_worst); if (gaps || frames_in < f + 239000 || claps < 17) right = 0; pz_input_stop(h); }
      OK(right && ms(most) < 0.1, "one wrong time, 6 to 300 ms early or late, on either side: the take loses nothing, claps at most %.2f ms off", ms(most)); }
    { Pair p = opens(48000, 48000, 64, 64, 0, 0.002, 0.004, 3e-4); for (int k = 0; k < 100; k++) { runs(&p, 0.1); IN->card.by_out.next += 1e-6; IN->card.by_in.next += 1e-6; } runs(&p, 5); OK(!gaps && ms(clap_worst) < 0.1, "a count that is a millionth of a frame early, 100 times: no new count, claps at most %.2f ms off", ms(clap_worst)); pz_input_stop(h); }
    static const uint32_t long_[4] = { 64, 512, 1024, 2048 };
    for (int b = 0; b < 4; b++) { double most = 0; int right = 1; for (int k = 1; k <= 6; k++) { if (k == 4 || k == 5) continue; Pair p = opens(48000, 48000, long_[b], long_[b], 0, 0.002, 0.004, 0.001 * k); runs(&p, 30); double off = clap_worst; if (k < 4) most = fmax(most, off); if (gaps || (k == 6 && ms(off) > 6)) right = 0; pz_input_stop(h); }
      OK(right && ms(most) < 1.5, "blocks of %u, every time wrong by up to 1, 2, 3 and 6 ms: nothing is cut out; up to 3 ms the claps are at most %.2f ms off", long_[b], ms(most)); }
    { Pair p = opens(48000, 48000, 64, 64, 0, 0.002, 0.004, 1e-5); p.in.first = 0.004; runs(&p, 30); double c[6]; int read = pz_input_clocks(h, c, 6); double far = read == 1 ? c[0] / c[1] / (c[2] / c[3]) - 1 : 1; OK(fabs(far) < 5e-6, "the first half second of a device's times is 4 ms off: by the clocks beside the take they run %.1f millionths apart; it is 0", 1e6 * far); pz_input_stop(h);
      p = opens(48000, 48000, 64, 64, 0, 0.002, 0.004, 1e-5); runs(&p, 1.5); OK(pz_input_clocks(h, c, 6) == 2, "after a second and a half they say that it is not measured yet"); pz_input_stop(h); }
    // The count of one side goes back to nothing, once a minute: what was measured before stays, and what comes after is added to it.
    for (int side = 0; side < 2; side++) { Pair p = opens(48000, 48000, 64, 64, 1e-4, 0.002, 0.004, 1e-3); double c[6], far = 0, least = 1e9; int right = 1; runs(&p, 60); for (int k = 0; k < 3; k++) { if (side) IN->card.turns = 0; else IN->card.turns_in = 0; for (int t = 0; t < 12; t++) { runs(&p, 5); if (pz_input_clocks(h, c, 6) != 1) { right = 0; continue; } far = fmax(far, fabs(c[0] / c[1] / (c[2] / c[3]) - 1.0001)); least = fmin(least, fmin(c[1], c[3])); } }
      OK(right && far < 3e-5 && least > 54 && fmin(c[1], c[3]) > 200, "%s counts from nothing again, three times in four minutes, times rough by 1 ms: how fast they run is known all the time, at most %.1f millionths off, from %.0f s and at the end from %.0f", side ? "the headphones' device" : "the input's device", 1e6 * far, least, fmin(c[1], c[3])); pz_input_stop(h); }
    for (int b = 0; b < 4; b++) { double most = 0; for (int side = 0; side < 2; side++) { Pair p = opens(48000, 48000, long_[b], long_[b], 0, 0.002, 0.004, 1e-5); runs(&p, 5); if (side) p.stall_out = b ? 1 : 8; else p.stall_in = b ? 1 : 8; runs(&p, 5); most = fmax(most, fabs(clap_last)); pz_input_stop(h); } OK(ms(most) < 0.1, "blocks of %u: a side stands still for a block (for 64: eight) and its count says nothing: afterwards claps at most %.2f ms off", long_[b], ms(most)); }
    { Pair p = opens(44100, 192000, 512, 64, 1e-4, 0.002, 0.004, 1e-5); int yes = IN->card.live != NULL; runs(&p, 10); OK(yes && claps > 15 && ms(clap_worst) < 1.1 && !gaps, "512 frames at 44.1 kHz in, 192 kHz out: it opens, claps at most %.2f ms off", ms(clap_worst)); pz_input_stop(h); }

    for (int kind = 0; kind < 4; kind++) { static const char *what[4] = { "the headphones", "the headphones, and their count says nothing", "the input", "both at once" };
        Pair p = opens(48000, 48000, 64, 64, 0, 0.002, 0.004, 1e-5); runs(&p, 5); uint64_t f = frames_in; if (kind == 0 || kind == 3) p.skip_out = 100; if (kind == 1) p.stall_out = 100; if (kind == 2 || kind == 3) p.skip_in = 100; runs(&p, 1); clap_worst = 0; int before = claps; runs(&p, 5);
        OK(claps > before + 7 && ms(clap_worst) < 0.1 && frames_in > f + 6 * 48000 - 2 * 6400 - 700, "%s leave out 133 ms, more than a block at a time can put right: %d claps from a second after it, at most %.2f ms off", what[kind], claps - before, ms(clap_worst)); pz_input_stop(h); }

    puts("ONE SIDE STOPS");
    { Pair p = opens(48000, 48000, 64, 64, 0, 0.002, 0.004, 1e-5); pz_input_way(h, 2); pz_input_listen(h, 1); IN->card.live->even_by = 0; runs(&p, 1); double had = looks(6); p.stop_in = 1; runs(&p, 0.2); double six = looks(6); runs(&p, 1); OK(had > 700 && looks(6) == six, "the input stands still and the headphones go on: place 6 stands still, so the window notices"); pz_input_stop(h); }
    { Pair p = opens(48000, 48000, 64, 64, 0, 0.002, 0.004, 1e-5); runs(&p, 1); p.stop_out = 1; runs(&p, 0.2); double six = looks(6); uint64_t f = frames_in; runs(&p, 1); OK(looks(6) == six && frames_in > f + 40000, "the headphones stand still and the input goes on: place 6 stands still, and the take loses nothing until the window ends it"); pz_input_stop(h); }

    puts("WHAT ONE HEARS");
    { static float y[256], x[256]; // a tone comes in; it must go out as the same tone, without a step
    for (int k = 0; k < 4; k++) { const double ri = k & 1 ? 44100 : 48000, ro = k & 2 ? 96000 : 48000; pz_input_start_memory_two(h, ri, ro, 1, 0, 64, 64, 0.001, 0.001, 0, fill, 0, 0, NULL, 0); pz_input_way(h, 2); pz_input_listen(h, 1); IN->card.live->even_by = 0;
        double ti = 100, to = 100.005, last = 0, before = 0, step = 0, top_ = 0; uint64_t ni = 0; const double stop = 112; double after = 0; int back = 0;
        for (; ti < 116;) { if (ti + 64 / ri < to - 128 / ro) { int gone = ti > stop && ti < stop + 1; for (int i = 0; i < 64; i++, ni++) x[i] = 0.3f * sinf((float)fmod(2 * M_PI * 200 * ni / ri, 2 * M_PI)); if (!gone) pz_input_turn_in(h, x, 64, 0, ti); ti += 64 / ri * (1 + 5e-5); }
            else { pz_input_turn_out(h, y, 128, 0, to); for (int i = 0; i < 64; i++) { double d = y[2 * i] - 2 * last + before; before = last; last = y[2 * i]; if (to > 102) step = fmax(step, fabs(y[2 * i] - before)); (void)d; if (to > 102 && to < stop) top_ = fmax(top_, fabs(last)); if (to > stop + 0.1 && to < stop + 0.95) after = fmax(after, fabs(last)); if (to > stop + 2 && fabs(last) > 0.5 * top_) back = 1; } to += 64 / ro * (1 - 5e-5); } }
        const double own = top_ * 2 * M_PI * 200 / ro; OK(top_ > 0.02 && step < fmax(4 * own, top_ / 6) && after == 0 && back, "%.0f in, %.0f out: a tone goes through without a crack (step %.4f, its own %.4f, top %.3f); the input stops: silence and not the last of it again and again; it comes back: heard again", ri, ro, step, own, top_); pz_input_stop(h); }

    }
    puts("TWO REAL DEVICES, MADE UP");
// The person has said that these are headphones; PLAIN_ is without that word.
#define PLAIN_(a, b, i, o) pz_input_start_two(h, (const uint8_t *)a, strlen(a), (const uint8_t *)b, strlen(b), i, o, 64, 0, fill, 0, 0, dry, 0)
#define TWO(a, b, i, o) pz_input_start_headphones(h, (const uint8_t *)a, strlen(a), (const uint8_t *)b, strlen(b), i, o, 64, 0, fill, 0, 0, dry, 0)
    struct { const char *in, *out; int i, o; const char *says; } no[] = { { "mic", "", 0, 0, "No device is chosen" }, { "", "ears", 0, 0, "No device is chosen" }, { "mic", "gone", 0, 0, "headphones are not connected" }, { "gone", "ears", 0, 0, "not connected" }, { "mic", "loud", 0, 0, "loudspeaker" }, { "mic", "many", 0, 0, "joined" }, { "ears", "both", 0, 0, "no input" }, { "mic", "mic", 0, 0, "way out" }, { "mic", "ears", 1, 0, "input is not there" }, { "mic", "ears", 0, 2, "way out" } };
    for (size_t i = 0; i < sizeof no / sizeof *no; i++) { memset(why, 0, 200); int yes = TWO(no[i].in, no[i].out, no[i].i, (uint32_t)no[i].o); pz_input_why(h, why, 199); OK(!yes && strstr((char *)why, no[i].says) && closed(), "refused: \"%s\" with \"%s\": %s", no[i].in, no[i].out, why); }
    for (int k = 0; k < 2; k++) { wont = k ? 22 : 21; memset(why, 0, 200); int yes = TWO("mic", "ears", 0, 0); pz_input_why(h, why, 199); OK(!yes && closed(), "%s does not start, as when another program holds it: both are closed; %s", k ? "the headphones' device" : "the input's device", why); } wont = 0;
    { int right = 1; for (deaf = 1; deaf < 5; deaf++) if (TWO("mic", "ears", 0, 0) || !closed()) right = 0; deaf = 0; OK(right, "the Mac would not tell of one of them when it is unplugged: neither is opened"); }
    for (int k = 0; k < 5; k++) { static const char *what[5] = { "the input's plug is pulled", "the headphones' plug is pulled", "the input's rate is changed", "the headphones' rate is changed", "the person stops" }; begins_take(44100); int yes = TWO("mic", "ears", 0, 0); int right = yes && devs[0].runs == 1 && devs[1].runs == 1 && devs[0].f != devs[1].f && looks(12) == 44100 && looks(13) == 512; static float a[128], b[1024]; double loud = 0; uint64_t f = 0;
        for (int t = 0; t < 400 && yes; t++) { if (t == 300) { f = frames_in; if (k < 4) tell(k & 1 ? 22 : 21, k < 2 ? kAudioDevicePropertyDeviceIsAlive : kAudioDevicePropertyNominalSampleRate); }
            AudioBufferList in = { 1, { { 1, 512, a } } }, out = { 1, { { 2, 4096, b } } }; AudioTimeStamp ti = { .mSampleTime = t * 128, .mHostTime = (uint64_t)((50 + t * 128 / 44100.0) / tick), .mFlags = 3 }, to = { .mSampleTime = t / 4 * 512, .mHostTime = (uint64_t)((50.02 + t / 4 * 512 / 44100.0) / tick), .mFlags = 3 };
            devs[0].f(21, &ti, &in, &ti, NULL, NULL, devs[0].ref); if (t % 4 == 0) { devs[1].f(22, &to, NULL, NULL, &out, &to, devs[1].ref); if (t > 310) for (int i = 0; i < 1024; i++) loud = fmax(loud, fabs(b[i])); } }
        right = right && looks(1) == (k < 4) && f > 1000 && (k < 4 ? frames_in == f : frames_in > f) && loud == 0; pz_input_stop(h); OK(right && closed(), "%s: %s, and both are closed", what[k], k < 4 ? "the recorder gets nothing more, the window is told" : "closed"); }
    { int yes = TWO("both", "both", 1, 2); OK(yes && !IN->card.pair && devs[3].runs == 1 && !devs[0].runs && !devs[1].runs, "the same device twice is one device"); pz_input_stop(h); }
    { int yes = TWO("both", "ears", 1, 0); OK(yes && IN->card.pair && devs[3].runs == 1 && devs[1].runs == 1, "an interface for the input with headphones elsewhere"); pz_input_stop(h); }

    puts("A LOUDSPEAKER, BY ITS OWN CALL ONLY");
#define LOUD(a, b, i, o) pz_input_start_speakers(h, (const uint8_t *)a, strlen(a), (const uint8_t *)b, strlen(b), i, o, 64, 0, fill, 0, 0, dry, 0)
    struct { const char *in, *out; int i, o; const char *says; } not_[] = { { "mic", "many", 0, 0, "joined" }, { "many", "many", 0, 0, "joined" }, { "mic", "gone", 0, 0, "loudspeaker is not connected" }, { "mic", "", 0, 0, "No device is chosen" }, { "mic", "loud", 0, 2, "way out for the song" } };
    for (size_t i = 0; i < sizeof not_ / sizeof *not_; i++) { memset(why, 0, 200); int yes = LOUD(not_[i].in, not_[i].out, not_[i].i, (uint32_t)not_[i].o); pz_input_why(h, why, 199); OK(!yes && strstr((char *)why, not_[i].says) && closed(), "refused by this call as well: \"%s\" with \"%s\": %s", not_[i].in, not_[i].out, why); }
    { const uint32_t was = devs[1].way; const char *name = devs[1].name; int right = 1; for (int k = 0; k < 4; k++) { mute_ = k == 2; if (k == 1) devs[1].name = ""; if (k == 0) devs[1].way = 0; memset(why, 0, 200); if (PLAIN_("mic", "ears", 0, 0) || !closed()) right = 0; pz_input_why(h, why, 199); if (!strstr((char *)why, "please say which")) right = 0; CardInfo c[8]; int n = cards(c, 8); for (int i = 0; i < n; i++) if (c[i].id == 22 && c[i].speakers != 3) right = 0; if (!TWO("mic", "ears", 0, 0) || pz_input_speakers(h)) right = 0; pz_input_way(h, 2); pz_input_listen(h, 1); if (looks(16) != 1) right = 0; pz_input_stop(h); if (!LOUD("mic", "ears", 0, 0) || !pz_input_speakers(h)) right = 0; pz_input_stop(h); mute_ = 0; devs[1].way = was; devs[1].name = name; } OK(right && closed(), "two devices, and the one for the ears says no kind, no name, has a source and does not say which, or is Bluetooth: only with the person's word, and then one can hear oneself; or as a loudspeaker"); }
    // The song gives zeros here, so anything that is not zero is the input.
    for (int k = 0; k < 6; k++) { static const char *what[6] = { "loudspeaker", "loudspeaker, whose rate was changed, opened again", "loudspeaker, unplugged and opened again", "headphones, named as a loudspeaker", "an interface for both, named as a loudspeaker", "headphones after a loudspeaker" }; const int one = k == 4, ears_ = k == 5; const char *in = one ? "both" : "mic", *out = one ? "both" : k == 3 ? "ears" : "loud"; Dev *di = &devs[one ? 3 : 0], *dn = &devs[one ? 3 : k == 3 || ears_ ? 1 : 2]; int right = 1; static float a[512], b[2048]; double loud = 0; for (int i = 0; i < 512; i++) a[i] = i % 7 ? 0.9f : -0.9f;
        for (int turn = 0; turn < 1 + (k == 1 || k == 2 || ears_); turn++) { begins_take(44100); const double rate = ears_ && turn ? 48000 : one ? 96000 : 48000; if (k == 1) devs[2].rate = turn ? 44100 : 48000; const int plain = ears_ && turn; if (ears_ && !turn) { LOUD("mic", "loud", 0, 0); pz_input_way(h, 2); pz_input_listen(h, 1); pz_input_stop(h); continue; }
            if (!plain && k < 3 && (TWO(in, out, 0, 0) || PLAIN_(in, out, 0, 0) || !closed())) right = 0; int yes = plain ? TWO("mic", "ears", 0, 0) : LOUD(in, out, 0, 0); if (!yes || pz_input_speakers(h) != !plain) { right = 0; continue; } const uint32_t n_out = one ? 64 : dn->block, n_in = one ? 64 : 128; const int m_in = one ? 2 : 1, m_out = one ? 4 : 2;
            for (int t = 0; t < 3000; t++) { if (t % 50 == 10) { pz_input_way(h, 2); live_way(IN->card.live, 2); } if (t % 50 == 11) { pz_input_listen(h, 1); live_listen(IN->card.live, 1); pz_input_level(h, 12); } if (t % 500 == 400 && !plain) pz_input_test(h); if (t == 2500 && (k == 1 || k == 2) && !turn) { tell(23, k == 1 ? kAudioDevicePropertyNominalSampleRate : kAudioDevicePropertyDeviceIsAlive); if (looks(1) != 1) right = 0; }
                AudioBufferList bi = { 1, { { (UInt32)m_in, n_in * (UInt32)m_in * 4, a } } }, bo = { 1, { { (UInt32)m_out, n_out * (UInt32)m_out * 4, b } } }; const double sec = 50 + t * n_in / (one ? 96000.0 : 44100.0); AudioTimeStamp ti = { .mSampleTime = t * n_in, .mHostTime = (uint64_t)(sec / tick), .mFlags = 3 };
                static int64_t due; if (!t) due = 0; if (one) { AudioTimeStamp to = { .mSampleTime = t * 64, .mHostTime = (uint64_t)((sec + 0.002) / tick), .mFlags = 3 }; di->f(24, &ti, &bi, &ti, &bo, &to, di->ref); for (uint32_t i = 0; i < n_out * (uint32_t)m_out; i++) loud = fmax(loud, fabs(b[i])); }
                else { di->f(21, &ti, &bi, &ti, NULL, NULL, di->ref); while (50 + due * n_out / (k == 1 && turn ? 44100.0 : rate) < sec) { AudioTimeStamp to = { .mSampleTime = (double)(due * n_out), .mHostTime = (uint64_t)((50.02 + due * n_out / (k == 1 && turn ? 44100.0 : rate)) / tick), .mFlags = 3 }; dn->f(dn->id, &to, NULL, NULL, &bo, &to, dn->ref); due++; for (uint32_t i = 0; i < n_out * 2; i++) loud = fmax(loud, fabs(b[i])); } } }
            if (frames_in < 100000 || looks(16) != plain) right = 0; pz_input_stop(h); if (!closed()) right = 0; }
        devs[2].rate = 48000; OK(right && (ears_ ? loud > 0.05 : loud == 0), "%s: %s", what[k], ears_ ? "one hears oneself again" : k < 3 ? "the calls for headphones refuse it; it opens by its own, records, and nothing of the input comes out" : "it records, and nothing of the input comes out"); }

threads:
    puts("A THREAD FOR EACH, AND STOPPED FROM A THIRD");
    { int right = 1; for (int k = 0; k < 40; k++) { begins_take(48000); pz_input_start_memory_two(h, 48000, 48000, 1, 0, 128, 64, 0, 0, 0, fill, 0, 0, dry, 0); pz_input_way(h, 2); pz_input_listen(h, 1); atomic_store(&going, 1); pthread_t a, b; pthread_create(&a, NULL, in_thread, NULL); pthread_create(&b, NULL, out_thread, NULL); usleep(30000); if (k % 4 == 1) pz_input_pull(h); if (looks(6) < 5) right = 0; pz_input_stop(h); uint64_t f = frames_in, g = given; usleep(3000); if (frames_in != f || given != g) right = 0; atomic_store(&going, 0); pthread_join(a, NULL); pthread_join(b, NULL); } OK(right, "40 times: both run at once, and after the stop neither calls anybody"); }
    pz_input_free(h); printf("%s: %d ok, %d failed\n", bad ? "NOT GOOD" : "ALL GOOD", fine, bad); return bad != 0;
}
