// A host for the tests: loads the plugin into this program only. Nothing is installed, no sound card is touched, nothing is heard.
#import <Cocoa/Cocoa.h>
#import <AudioToolbox/AudioToolbox.h>
#import <AudioToolbox/AUCocoaUIView.h>
#include <dlfcn.h>
#include <pthread.h>
#include <stdatomic.h>
#include <mach/mach.h>
static int bad, all_;
#define CHECK(name, ok, ...) do { BOOL y_ = (ok); all_++; bad += !y_; printf("%s  %s: ", y_ ? "ok " : "BAD", name); printf("" __VA_ARGS__); puts(""); fflush(stdout); } while (0)
static AudioComponent comp;
static double now_us(void) { return clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) / 1e3; } // what this thread worked: another program on this Mac does not count
typedef struct { AudioUnit u; double rate, beat, bpm; Boolean plays; double at; UInt32 slice; bool hop; double worst, sum; int slices; double cycle_from, cycle_to; OSStatus e; } Host;
static OSStatus h_beat(void *v, Float64 *b, Float64 *t) { Host *h = v; if (b) *b = h->beat; if (t) *t = h->bpm; return noErr; }
static OSStatus h_state(void *v, Boolean *plays, Boolean *changed, Float64 *at, Boolean *cycles, Float64 *a, Float64 *b) { Host *h = v; if (plays) *plays = h->plays; if (changed) *changed = false; if (at) *at = h->at; if (cycles) *cycles = h->cycle_to > 0; if (a) *a = h->cycle_from; if (b) *b = h->cycle_to; return noErr; }
static AudioComponent put_in(NSString *path) {
  NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[path stringByAppendingPathComponent:@"Contents/Info.plist"]], *c = [info[@"AudioComponents"] firstObject];
  void *d = dlopen([[path stringByAppendingPathComponent:@"Contents/MacOS"] stringByAppendingPathComponent:info[@"CFBundleExecutable"]].fileSystemRepresentation, RTLD_NOW); if (!d) { printf("%s\n", dlerror()); exit(2); }
  AudioComponentFactoryFunction f = (AudioComponentFactoryFunction)dlsym(d, [c[@"factoryFunction"] UTF8String]); AudioComponentDescription k = {0}; const char *t = [c[@"type"] UTF8String], *s = [c[@"subtype"] UTF8String], *m = [c[@"manufacturer"] UTF8String];
#define FOUR(x) ((UInt32)x[0] << 24 | x[1] << 16 | x[2] << 8 | x[3])
  k.componentType = FOUR(t); k.componentSubType = FOUR(s); k.componentManufacturer = FOUR(m); return AudioComponentRegister(&k, (__bridge CFStringRef)c[@"name"], [c[@"version"] unsignedIntValue], f);
}
static bool start(Host *h, double rate, UInt32 slice) {
  *h = (Host){.rate = rate, .bpm = 120, .slice = slice}; if (AudioComponentInstanceNew(comp, &h->u)) return false;
  AudioStreamBasicDescription f = {rate, kAudioFormatLinearPCM, kAudioFormatFlagsNativeFloatPacked | kAudioFormatFlagIsNonInterleaved, 4, 1, 4, 2, 32, 0}; HostCallbackInfo c = {.hostUserData = h, .beatAndTempoProc = h_beat, .transportStateProc = h_state};
  return !AudioUnitSetProperty(h->u, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Output, 0, &f, sizeof f) && !AudioUnitSetProperty(h->u, kAudioUnitProperty_MaximumFramesPerSlice, 0, 0, &slice, 4) && !AudioUnitSetProperty(h->u, kAudioUnitProperty_HostCallbacks, 0, 0, &c, sizeof c) && !AudioUnitInitialize(h->u);
}
static void stop(Host *h) { AudioUnitUninitialize(h->u); AudioComponentInstanceDispose(h->u); h->u = NULL; }
// What a thread asks memory for while it makes a slice. The system calls these two for every piece; nobody else here has set them.
typedef void Logger(uint32_t what, uintptr_t a, uintptr_t b, uintptr_t c, uintptr_t d, uint32_t skip);
extern Logger *malloc_logger, *__syscall_logger;
static _Atomic(pthread_t) slicing; static atomic_int asked; // no variable of the thread: a new thread asks memory for that, and would come here for ever
static void counts(uint32_t what, uintptr_t a, uintptr_t b, uintptr_t c, uintptr_t d, uint32_t skip) { if (pthread_self() == atomic_load(&slicing) && what & (2 | 16)) atomic_fetch_add(&asked, 1); }
static void count_from_here(void) { malloc_logger = __syscall_logger = counts; atomic_store(&asked, 0); }
static int counted(void) { return atomic_load(&asked); } // they stay set: another thread may be about to call them
typedef struct { Host *h; UInt32 n; float *l, *r; } Pull;
static void *pull(void *v) {
  Pull *p = v; struct { AudioBufferList b; AudioBuffer more; } io; io.b.mNumberBuffers = 2; io.b.mBuffers[0] = (AudioBuffer){1, p->n * 4, p->l}; io.b.mBuffers[1] = (AudioBuffer){1, p->n * 4, p->r};
  AudioTimeStamp t = {.mSampleTime = p->h->at, .mFlags = kAudioTimeStampSampleTimeValid}; AudioUnitRenderActionFlags f = 0; double a = now_us(); atomic_store(&slicing, pthread_self()); OSStatus e = AudioUnitRender(p->h->u, &f, &t, 0, p->n, &io.b); atomic_store(&slicing, NULL); double us = now_us() - a; if (e) p->h->e = e;
  p->h->sum += us; p->h->slices++; if (us > p->h->worst) p->h->worst = us; return NULL;
}
// So many frames, in slices, each from a new thread if `hop` (with 512 KB of stack, as a host's threads have).
static void run(Host *h, float *l, float *r, size_t n) {
  for (size_t i = 0; i < n;) {
    UInt32 m = (UInt32)MIN(h->slice, n - i); Pull p = {h, m, l + i, r + i};
    if (h->hop) { pthread_attr_t a; pthread_attr_init(&a); pthread_attr_setstacksize(&a, 512 << 10); pthread_t t; pthread_create(&t, &a, pull, &p); pthread_join(t, NULL); pthread_attr_destroy(&a); } else pull(&p);
    h->at += m; if (h->plays) { h->beat += m * h->bpm / 60 / h->rate; if (h->cycle_to > 0 && h->beat >= h->cycle_to) h->beat -= h->cycle_to - h->cycle_from; } i += m;
  }
}
static OSStatus midi(Host *h, int a, int b, int c, UInt32 at) { return MusicDeviceMIDIEvent(h->u, a, b, c, at); }
typedef struct { size_t at; int a, b, c; } Midi;
// The same with keys at their frames, told to the slice they fall into.
static void play(Host *h, float *l, float *r, size_t n, const Midi *m, int count) {
  int k = 0; for (size_t i = 0; i < n; i += h->slice) { size_t s = MIN(h->slice, n - i); while (k < count && m[k].at < i + s) { midi(h, m[k].a, m[k].b, m[k].c, (UInt32)(m[k].at - MIN(m[k].at, i))); k++; } run(h, l + i, r + i, s); }
}
static double peak(const float *x, size_t n) { double m = 0; for (size_t i = 0; i < n; i++) m = fmax(m, fabsf(x[i])); return m; }
static double rms(const float *x, size_t n) { double m = 0; for (size_t i = 0; i < n; i++) m += (double)x[i] * x[i]; return sqrt(m / n); }
static double apart(const float *a, const float *b, size_t n) { double m = 0; for (size_t i = 0; i < n; i++) m = fmax(m, fabs((double)a[i] - b[i])); return m; }
static double steepest(const float *x, size_t n) { double m = 0; for (size_t i = 1; i < n; i++) m = fmax(m, fabsf(x[i] - x[i - 1])); return m; }
static double pitch(const float *x, size_t n, double rate, double lo, double hi) { // by the best match with itself, between two pitches
  double best = -1, at = 0; int a = rate / hi, b = rate / lo; double *c = calloc(b + 2, 8); for (int k = a - 1; k <= b + 1; k++) { double s = 0, e = 1e-12, f = 1e-12; for (size_t i = 0; i + k < n; i++) { s += (double)x[i] * x[i + k]; e += (double)x[i] * x[i]; f += (double)x[i + k] * x[i + k]; } c[k] = s / sqrt(e * f); }
  for (int k = a; k <= b; k++) if (c[k] > best + .002 && c[k] >= c[k - 1] && c[k] >= c[k + 1]) { best = c[k]; double d = c[k - 1] - 2 * c[k] + c[k + 1]; at = k + (d ? .5 * (c[k - 1] - c[k + 1]) / d : 0); } free(c); return at ? rate / at : 0;
}
static double footprint(void) { task_vm_info_data_t i; mach_msg_type_number_t c = TASK_VM_INFO_COUNT; task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&i, &c); return i.phys_footprint / 1048576.; }
static CFArrayRef presets(Host *h) { CFArrayRef a = NULL; UInt32 n = sizeof a; AudioUnitGetProperty(h->u, kAudioUnitProperty_FactoryPresets, 0, 0, &a, &n); return a; }
static bool preset(Host *h, int i) { AUPreset p = {i, CFSTR("")}; return !AudioUnitSetProperty(h->u, kAudioUnitProperty_PresentPreset, 0, 0, &p, sizeof p); }
static NSDictionary *state(Host *h) { CFPropertyListRef p = NULL; UInt32 n = sizeof p; AudioUnitGetProperty(h->u, kAudioUnitProperty_ClassInfo, 0, 0, &p, &n); return CFBridgingRelease(p); }
static bool restore(Host *h, NSDictionary *d) { NSData *x = [NSPropertyListSerialization dataWithPropertyList:d format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil]; CFPropertyListRef p = (__bridge CFPropertyListRef)[NSPropertyListSerialization propertyListWithData:x options:0 format:nil error:nil]; return !AudioUnitSetProperty(h->u, kAudioUnitProperty_ClassInfo, 0, 0, &p, sizeof p); }
typedef struct { AudioUnitParameterID id; float low, high, start; char name[52]; } Par;
static int params(Host *h, Par *out) { AudioUnitParameterID ids[128]; UInt32 n = sizeof ids; if (AudioUnitGetProperty(h->u, kAudioUnitProperty_ParameterList, 0, 0, ids, &n)) return 0; for (UInt32 i = 0; i < n / 4; i++) { AudioUnitParameterInfo f; UInt32 m = sizeof f; AudioUnitGetProperty(h->u, kAudioUnitProperty_ParameterInfo, 0, ids[i], &f, &m); out[i] = (Par){ids[i], f.minValue, f.maxValue, f.defaultValue}; strlcpy(out[i].name, f.name, 52); if (f.cfNameString) CFRelease(f.cfNameString); } return n / 4; }
static float value(Host *h, AudioUnitParameterID id) { Float32 v = NAN; AudioUnitGetParameter(h->u, id, 0, 0, &v); return v; }
static void spin(double s) { NSDate *d = [NSDate dateWithTimeIntervalSinceNow:s]; while (d.timeIntervalSinceNow > 0) @autoreleasepool { [NSRunLoop.mainRunLoop runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:.005]]; } }
