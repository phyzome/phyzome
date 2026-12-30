// The sound's own flower: eleven rings cut from three papers. The engine works out its numbers from two seconds of the sound (its middle is how a note begins,
// its edge how it ends). While something plays, eight bands of what is heard move through it from the middle to the edge.
#import "plug.h"
#include <Accelerate/Accelerate.h>

#define RINGS 11
#define TURN_ 360
#define PAST 96
#define WINDOW 2048
static const double RING = .05, SWING = .8, BRIGHT = .4, HOLD = .6;

bool flower_of(NSString *preset, NSString *turned, Flower *f) { // slow: ten to fifty thousandths of a second, never on the sound thread
  float out[200]; const char *t = preset.UTF8String, *set = turned.UTF8String; if (!t || !set) return false;
  uint32_t n = E.flower(t, strlen(t), set, strlen(set), out, 200);
  if (n != 189) return false;
  f->petals = (int)out[0]; memcpy(f->n, out + 1, sizeof f->n); return f->petals >= 3;
}

@implementation PhyzomeUnitEar { float past[PAST][10]; double when[PAST], now, peak[9], smooth[9], held, bright; int head; float red; FFTSetup fft; unsigned seen; }
- (instancetype)init { if ((self = [super init])) { fft = vDSP_create_fftsetup(11, kFFTRadix2); for (int i = 0; i < PAST; i++) when[i] = -1; held = -.7; } return self; }
- (void)dealloc { vDSP_destroy_fftsetup(fft); }
- (float)listen:(Plug *)p seconds:(double)dt {
  static const double EDGE[9] = {60, 130, 240, 420, 700, 1150, 1900, 3200, 6500};
  float x[WINDOW], re[WINDOW / 2], im[WINDOW / 2]; unsigned at = atomic_load_explicit(&p->ear_at, memory_order_acquire); double e = 0, h[9]; now += dt;
  bool still = at == seen; seen = at; // a host that stopped asking leaves its last sound in there
  for (int i = 0; i < WINDOW; i++) { float v = still ? 0 : atomic_load_explicit(&p->ear[(at - WINDOW + i) % EAR], memory_order_relaxed); e += v * v; x[i] = v * (.42 - .5 * cos(2 * M_PI * i / WINDOW) + .08 * cos(4 * M_PI * i / WINDOW)); }
  DSPSplitComplex z = {re, im}; vDSP_ctoz((DSPComplex *)x, 2, &z, 1, WINDOW / 2); vDSP_fft_zrip(fft, &z, 1, 11, kFFTDirection_Forward); im[0] = 0;
  for (int k = 0; k < 8; k++) { int a = MAX(1, (int)round(EDGE[k] * WINDOW / p->rate)), b = MIN(WINDOW / 2, MAX(a + 1, (int)round(EDGE[k + 1] * WINDOW / p->rate))); double q = 0; for (int i = a; i < b; i++) q += re[i] * re[i] + im[i] * im[i]; h[k] = sqrt(q) / (2. * WINDOW); }
  h[8] = sqrt(e / WINDOW); double lo = h[1] + h[2] + h[3], hi = h[4] + h[5] + h[6] + h[7], b = h[8] > .006 ? hi / (lo + hi + 1e-4) : 0;
  // Calm on purpose: loud and soft come and go slowly, and a colour stays for a while.
  bright += (b - bright) * (1 - exp(-dt / .055)); held += dt; float want = bright > (red ? .2 : .3); if (want != red && held >= HOLD) { red = want; held = 0; }
  float *to = past[head];
  for (int k = 0; k < 9; k++) { peak[k] = fmax(fmax(peak[k] * exp(-dt / 20), h[k]), k == 8 ? .02 : .001); double y = h[k] / peak[k]; smooth[k] += (y - smooth[k]) * (1 - exp(-dt / (y > smooth[k] ? .14 : .8))); to[k] = smooth[k]; }
  to[9] = red; when[head] = now; head = (head + 1) % PAST; return h[8];
}
- (const float *)ago:(double)s { double t = now - s + 1e-6; for (int i = 0; i < PAST; i++) { int k = (head - 1 - i + 2 * PAST) % PAST; if (when[k] < 0) return NULL; if (when[k] <= t) return past[k]; } return NULL; }
@end

void flower_draw(CGContextRef g, const Flower *f, CGPoint c, double radius, double on, PhyzomeUnitEar *ear) {
  static const CGFloat INKS[3][4] = {{.098, .098, .125, 1}, {.953, .933, .890, 1}, {.722, .078, .165, 1}}; // ink, paper, red
  double lines[RINGS][TURN_], step = 168. / RINGS, heavy = .55 * fmin(1, f->n[0] / 100 * 1.1) - .1, r = 20 - step * .6; bool reds[RINGS]; int arms = f->petals, K = MIN(8, 36 / arms); double *below = NULL;
  for (int i = 0; i < RINGS; i++) {
    const float *n = f->n + 1 + 17 * i, *F = on > 0 ? [ear ago:i * RING] : NULL; double own = step * (i % 2 ? 1 - heavy : 1 + heavy), e = F ? F[8] : 0, co[16]; r += own; double A = fmin(1.5 * step + 6, r * .42);
    for (int k = 0; k < K; k++) { double x = n[1 + 2 * k] / 127, y = n[2 + 2 * k] / 127, a = hypot(x, y), m = 1 - .62 * on, z = F ? on * SWING * F[k] * (k ? .95 / sqrt(k) : .8) * (.15 + 1.2 * e) : 0; co[2 * k] = x * m + (a > 1e-6 ? x / a : 1) * z; co[2 * k + 1] = y * m + (a > 1e-6 ? y / a : 0) * z; }
    for (int j = 0; j < TURN_; j++) {
      double w = 0; for (int k = 0; k < K; k++) { double u = (k + 1) * arms * j * 2 * M_PI / TURN_; w += co[2 * k] * cos(u) - co[2 * k + 1] * sin(u); }
      double x = r + A * (on * 1.25 * tanh(w / 1.25) + (1 - on) * w); lines[i][j] = below ? fmax(x, below[j] + own * .42) : fmax(0, x);
    }
    reds[i] = F ? F[9] > .5 : n[0] / 1000 > BRIGHT; below = lines[i];
  }
  double far = 1; for (int j = 0; j < TURN_; j++) far = fmax(far, below[j]);
  const float *F = on > 0 ? [ear ago:0] : NULL; double rest = 182 / far, size = (rest * (1 - on) + fmin(rest, 1) * (.95 + .07 * (F ? F[8] : 0)) * on) * radius / 200;
  for (int i = RINGS - 1; i >= 0; i--) {
    CGContextBeginPath(g); for (int j = 0; j < TURN_; j++) { double u = j * 2 * M_PI / TURN_, l = lines[i][j] * size; if (j) CGContextAddLineToPoint(g, c.x + l * sin(u), c.y - l * cos(u)); else CGContextMoveToPoint(g, c.x + l * sin(u), c.y - l * cos(u)); }
    CGContextClosePath(g); CGContextSetRGBFillColor(g, INKS[i % 2 ? 1 : reds[i] ? 2 : 0][0], INKS[i % 2 ? 1 : reds[i] ? 2 : 0][1], INKS[i % 2 ? 1 : reds[i] ? 2 : 0][2], 1); CGContextFillPath(g);
  }
}
