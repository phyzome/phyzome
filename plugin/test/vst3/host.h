// The Audio Unit's tests, asked of the VST3: the same names, over v.h. Loads the plugin into this program only. Nothing is installed, no sound card is touched, nothing is heard.
#import "v.h"
#import <AudioToolbox/AudioToolbox.h>
#include <dlfcn.h>
#include <pthread.h>
#include <stdatomic.h>
#include <mach/mach.h>
static int bad, all_;
#define CHECK(name, ok, ...) do { BOOL y_ = (ok); all_++; bad += !y_; printf("%s  %s: ", y_ ? "ok " : "BAD", name); printf("" __VA_ARGS__); puts(""); fflush(stdout); } while (0)
typedef VHost Host; typedef VPar Par;
static NSArray<NSDictionary *> *ready;
static double now_us(void) { return clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) / 1e3; } // what this thread worked: another program on this Mac does not count
static void put_in(NSString *path) { if (!v_load(path)) { puts("not loaded"); exit(2); } ready = [NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:[path stringByAppendingPathComponent:@"Contents/Resources/ready.json"]] options:0 error:nil]; }
static bool start(Host *h, double rate, UInt32 slice) { return v_start(h, rate, slice); }
static void stop(Host *h) { v_stop(h); }
// What a thread asks memory for while it makes a slice. The system calls these two for every piece; nobody else here has set them.
typedef void Logger(uint32_t what, uintptr_t a, uintptr_t b, uintptr_t c, uintptr_t d, uint32_t skip);
extern Logger *malloc_logger, *__syscall_logger;
static _Atomic(pthread_t) slicing; static atomic_int asked; // no variable of the thread: a new thread asks memory for that, and would come here for ever
static void counts(uint32_t what, uintptr_t a, uintptr_t b, uintptr_t c, uintptr_t d, uint32_t skip) { if (pthread_self() == atomic_load(&slicing) && what & (2 | 16)) atomic_fetch_add(&asked, 1); }
static void around(bool begins) { atomic_store(&slicing, begins ? pthread_self() : NULL); }
static void count_from_here(void) { v_around = around; malloc_logger = __syscall_logger = counts; atomic_store(&asked, 0); }
static int counted(void) { return atomic_load(&asked); } // they stay set: another thread may be about to call them
typedef struct { Host *h; UInt32 n; float *l, *r; } Pull;
static void *pull(void *v) { Pull *p = v; double a = now_us(); v_slice(p->h, p->n, p->l, p->r); double us = now_us() - a; p->h->sum += us; p->h->slices++; if (us > p->h->worst) p->h->worst = us; return NULL; }
// So many frames, in slices, each from a new thread if `hop` (with 512 KB of stack, as a host's threads have).
static void run(Host *h, float *l, float *r, size_t n) {
  for (size_t i = 0; i < n;) {
    UInt32 m = (UInt32)MIN(h->slice, n - i); Pull p = {h, m, l + i, r + i};
    if (h->hop) { pthread_attr_t a; pthread_attr_init(&a); pthread_attr_setstacksize(&a, 512 << 10); pthread_t t; pthread_create(&t, &a, pull, &p); pthread_join(t, NULL); pthread_attr_destroy(&a); } else pull(&p);
    h->at += m; if (h->plays) { h->beat += m * h->bpm / 60 / h->rate; if (h->cycle_to > 0 && h->beat >= h->cycle_to) h->beat -= h->cycle_to - h->cycle_from; } i += m;
  }
}
static void midi(Host *h, int a, int b, int c, UInt32 at) { v_midi(h, a, b, c, at); }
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
// In a project the sound lies as "PHYZOME1", its length and a text.
static NSData *packed(id o) { NSData *d = [NSJSONSerialization dataWithJSONObject:o options:0 error:nil]; NSMutableData *m = [NSMutableData dataWithBytes:"PHYZOME1" length:8]; uint32_t n = (uint32_t)d.length; [m appendBytes:&n length:4]; [m appendData:d]; return m; }
static NSDictionary *state(Host *h) { NSData *d = v_state(h); return d.length > 12 ? [NSJSONSerialization JSONObjectWithData:[d subdataWithRange:NSMakeRange(12, d.length - 12)] options:0 error:nil] : nil; }
static bool restore(Host *h, NSDictionary *d) { return v_restore(h, packed(d)); }
static bool preset(Host *h, int i) { return i < (int)ready.count && restore(h, @{@"preset": ready[i][@"preset"], @"title": ready[i][@"title"], @"gain": ready[i][@"gain"], @"ready": ready[i][@"id"]}); }
static int params(Host *h, Par *out) { return v_params(h, out); }
static float value(Host *h, UInt32 id) { return v_value(h, id); }
static void spin(double s) { NSDate *d = [NSDate dateWithTimeIntervalSinceNow:s]; while (d.timeIntervalSinceNow > 0) @autoreleasepool { [NSRunLoop.mainRunLoop runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:.005]]; } }
