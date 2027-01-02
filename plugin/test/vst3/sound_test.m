// What is heard.   sound_test PHYZOME.vst3 REFERENCES
#include "host.h"
static float *L, *R, *L2, *R2;
static float *wav(NSString *path, size_t *frames) { NSData *d = [NSData dataWithContentsOfFile:path]; const uint8_t *b = d.bytes; size_t i = 12; while (memcmp(b + i, "data", 4)) i += 8 + *(uint32_t *)(b + i + 4); size_t n = *(uint32_t *)(b + i + 4) / 3; float *x = malloc(n * 4); for (size_t k = 0; k < n; k++) { const uint8_t *q = b + i + 8 + 3 * k; x[k] = ((int32_t)((uint32_t)q[0] << 8 | (uint32_t)q[1] << 16 | (uint32_t)q[2] << 24) >> 8) / 8388608.f; } *frames = n / 2; return x; }
static double whole(float x) { return (int)roundf(fminf(fmaxf(x, -1), 1) * 8388607.f); }
static int keys(NSString *path, Midi *m) { int c = 0; for (NSString *s in [[NSString stringWithContentsOfFile:path encoding:4 error:nil] componentsSeparatedByString:@"\n"]) { int k, v; size_t a, b; if (sscanf(s.UTF8String, "%d %d %zu %zu", &k, &v, &a, &b) != 4) continue; m[c++] = (Midi){a, 0x90, k, v}; m[c++] = (Midi){b, 0x80, k, 0}; } for (int i = 1; i < c; i++) for (int j = i; j > 0 && (m[j].at < m[j - 1].at || (m[j].at == m[j - 1].at && m[j].a < m[j - 1].a)); j--) { Midi t = m[j]; m[j] = m[j - 1]; m[j - 1] = t; } return c; }
int main(int argc, char **argv) { @autoreleasepool {
  put_in(@(argv[1])); NSString *refs = @(argv[2]); size_t N = 48000 * 12; L = calloc(N, 4); R = calloc(N, 4); L2 = calloc(N, 4); R2 = calloc(N, 4); Midi m[256];
  int many = (int)ready.count;

  { Host h; start(&h, 48000, 512);
    CHECK("41 ready sounds", many == 41, "%d", many);
    run(&h, L, R, 48000); CHECK("silent before a key", peak(L, 48000) == 0 && peak(R, 48000) == 0); stop(&h); }

  // 1. The same samples as the command line writes. Its file has 24 bits: rounded to those in its way, every number has to be the same.
  double most = 0; int whole_ = 0, odd = 0, same = 0, tried = 0, hops = 0, hands = 0, near = 0; NSMutableString *off = [NSMutableString string];
  for (int i = 0; i < many; i++) for (int slow = 0; slow < 2; slow++) {
    NSString *id_ = [ready[i][@"id"] stringByAppendingString:slow ? @"@100" : @""], *f = [refs stringByAppendingPathComponent:id_]; if (![NSFileManager.defaultManager fileExistsAtPath:[f stringByAppendingString:@".wav"]]) continue;
    size_t n; float *w = wav([f stringByAppendingString:@".wav"], &n); n = MIN(n, N); Host h; start(&h, 48000, i % 3 == 0 ? 512 : i % 3 == 1 ? 237 : 1024); preset(&h, i); h.plays = true; if (slow) h.bpm = 100; h.hop = i % 4 == 0; hops += h.hop;
    int c = keys([f stringByAppendingString:@".notes"], m); play(&h, L, R, n, m, c); double d = 0; int o = 0; for (size_t k = 0; k < n; k++) { double e = fmax(fabs(whole(L[k]) - w[2 * k] * 8388608.), fabs(whole(R[k]) - w[2 * k + 1] * 8388608.)); d = fmax(d, e); o += e > 0; } 
    // A hand does not say how long a note will be, nor which keys are one grip: strings are bowed and fingered otherwise than written ones. As loud they have to be.
    if ([@[@"steel_guitar", @"steel_strum", @"nylon_guitar", @"violin"] containsObject:ready[i][@"id"]]) { double ours = 0, theirs = 0; for (size_t k = 0; k < n; k++) { ours += L[k] * L[k] + R[k] * R[k]; theirs += w[2 * k] * w[2 * k] + w[2 * k + 1] * w[2 * k + 1]; } double by = 10 * log10(ours / theirs); hands++; if (fabs(by) > 3 || h.e) [off appendFormat:@" %@ %.1f dB", id_, by]; else near++; free(w); stop(&h); continue; }
    tried++; odd += o; whole_ += d == 0; if (d <= slow && !h.e && rms(L, n) > .001) same++; else [off appendFormat:@" %@ %.2f", id_, d]; most = fmax(most, d); free(w); stop(&h); }
  CHECK("the same sound as the command line, sample for sample", same == tried && tried + hands >= 41 && near == hands, "%d of %d renders to the last bit, %d of %d played on strings as loud (41 sounds, eight also at 100 beats a minute, where the tempo comes after the sound was opened; there %d samples are one step of 24 bits apart), largest difference %.0f, %d of them with every slice on another thread%s", whole_, tried, near, hands, odd, most, hops, off.UTF8String);

  // 2. Bouncing: other slices, other threads, the same samples.
  double worst = 0; int cases = 0;
  for (int i = 0; i < many; i += 3) for (int q = 0; q < 3; q++) { double rate = (double[]){48000, 44100, 96000}[q]; Host a, b; start(&a, rate, 64); start(&b, rate, 4096); preset(&a, i); preset(&b, i); a.plays = b.plays = true; a.beat = b.beat = 7.3; a.bpm = b.bpm = 97.5; b.hop = true; 
    Midi k[] = {{1000, 0x90, 45, 100}, {9000, 0x90, 52, 60}, {20011, 0xe0, 0, 100}, {30000, 0x80, 45, 0}, {40000, 0xb0, 64, 127}, {50001, 0x80, 52, 0}, {60000, 0xe0, 0, 64}, {70000, 0xb0, 64, 0}, {80000, 0x90, 60, 127}, {90000, 0x80, 60, 0}};
    play(&a, L, R, 131072, k, 10); play(&b, L2, R2, 131072, k, 10); worst = fmax(worst, fmax(apart(L, L2, 131072), apart(R, R2, 131072))); cases++; stop(&a); stop(&b); }
  CHECK("a bounce in large slices is what was played in small ones", worst == 0, "%d cases at 44.1, 48 and 96 kHz with wheel and pedal, 64 against 4,096 frames, largest difference %g", cases, worst);

  // 3. Rates
  bool pitches = true, starts = true, quiet = true, latency = true; NSMutableString *said = [NSMutableString string];
  for (int q = 0; q < 5; q++) { double rate = (double[]){44100, 48000, 88200, 96000, 192000}[q]; Host h; start(&h, rate, 512); preset(&h, 9); double late = v_latency(&h) / rate;
    size_t on = 12345; Midi k[] = {{on, 0x90, 45, 110}}; play(&h, L, R, rate * 1.5, k, 1); size_t first = 0; while (first < rate && fabsf(L[first]) < 1e-5) first++; double hz = pitch(L + (size_t)(rate * .6), rate * .25, rate, 80, 150), gap = (first - (on + late * rate)) / rate * 1000;
    [said appendFormat:@" %g kHz: %.2f Hz, first sample %+.2f ms, latency %.0f frames;", rate / 1000, hz, gap, late * rate]; if (fabs(hz - 110) > .4) pitches = false; if (gap < -.8 || gap > 1) starts = false; if (peak(L, on - 1) > 1e-6) quiet = false; if (fabs(late * rate - round(late * rate)) > 1e-6) latency = false; stop(&h); }
  CHECK("right pitch and right moment at every rate", pitches && starts && quiet && latency, "%s", said.UTF8String);
  { double left = -200; int is[] = {0, 5, 14, 19}; for (int x = 0; x < 4; x++) { Host a, b; start(&a, 48000, 512); start(&b, 96000, 512); preset(&a, is[x]); preset(&b, is[x]); a.plays = b.plays = true; Midi k[] = {{4800, 0x90, 50, 100}, {24000, 0x80, 50, 0}}, k2[] = {{9600, 0x90, 50, 100}, {48000, 0x80, 50, 0}}; play(&a, L, R, 96000, k, 2); play(&b, L2, R2, 192128, k2, 2); double d = 0, s = 0; for (size_t i = 0; i < 95000; i++) { double e = L2[2 * i + 64] - L[i]; d += e * e; s += (double)L[i] * L[i]; } left = fmax(left, 10 * log10(d / s)); stop(&a); stop(&b); }
    CHECK("96 kHz is the same sound as 48", left < -40, "what differs is at most %.0f dB of it (the top above 22 kHz)", left); }

  // 4. Wheel, pedal, all up
  { Host h; start(&h, 48000, 256); preset(&h, 9); midi(&h, 0x90, 45, 110, 0); run(&h, L, R, 38400); double a = pitch(L + 19200, 12000, 48000, 80, 160); midi(&h, 0xe0, 127, 127, 0); run(&h, L, R, 38400); double b = pitch(L + 14400, 12000, 48000, 80, 160), st = steepest(L, 1000); midi(&h, 0xe0, 0, 0, 0); run(&h, L, R, 24000); double c = pitch(L + 9600, 12000, 48000, 80, 160); midi(&h, 0xe0, 0, 64, 0); run(&h, L, R, 24000); double d = pitch(L + 9600, 12000, 48000, 80, 160);
    CHECK("the wheel: two keys up, two down, back", fabs(12 * log2(b / a) - 2) < .05 && fabs(12 * log2(c / a) + 2) < .05 && fabs(12 * log2(d / a)) < .05, "%.2f, %.2f, %.2f keys, steepest step %.3f", 12 * log2(b / a), 12 * log2(c / a), 12 * log2(d / a), st); stop(&h);
    start(&h, 48000, 256); preset(&h, 17); midi(&h, 0x90, 60, 100, 0); run(&h, L, R, 38400); a = pitch(L + 24000, 12000, 48000, 200, 330); midi(&h, 0xe0, 127, 127, 0); midi(&h, 0x90, 64, 100, 0); run(&h, L, R, 48000); b = pitch(L + 30000, 12000, 48000, 200, 420); CHECK("the wheel on a gliding lead", fabs(12 * log2(b / a) - 6) < .25, "a slide of four keys and two of the wheel: %.2f", 12 * log2(b / a)); stop(&h); }
  { Host h; start(&h, 48000, 256); int organ = 1; preset(&h, organ); midi(&h, 0xb0, 64, 127, 0); midi(&h, 0x90, 60, 100, 0); run(&h, L, R, 24000); midi(&h, 0x80, 60, 0, 0); run(&h, L, R, 48000); double held = rms(L + 24000, 24000); midi(&h, 0xb0, 64, 0, 0); run(&h, L, R, 192000); double after = rms(L + 180000, 12000);
    CHECK("the pedal holds, and lets go", held > .01 && after < held / 1000, "%.4f with it, %.6f behind it", held, after);
    midi(&h, 0xb0, 64, 127, 0); for (int k = 0; k < 6; k++) midi(&h, 0x90, 50 + 3 * k, 100, 0); run(&h, L, R, 24000); midi(&h, 0xb0, 123, 0, 0); run(&h, L, R, 192000); double off = rms(L + 180000, 12000); CHECK("all notes off, the pedal down too", off < 1e-5, "%.7f", off);
    for (int k = 0; k < 6; k++) midi(&h, 0x90, 50 + 3 * k, 100, 0); run(&h, L, R, 24000); double before = steepest(L + 12000, 12000), stand = L[23999]; midi(&h, 0xb0, 120, 0, 0); run(&h, L, R, 24000); double s = fmax(steepest(L, 2000), fabs(L[0] - stand)); CHECK("all sound off: gone in 6 ms, no click", peak(L + 300, 20000) == 0 && s <= before * 1.2, "steepest step %.4f, before %.4f", s, before); stop(&h); }

  // 5. The host's tempo and place
  { double d = 0; Host a, b; int prowler = 0; for (int i = 0; i < many; i++) if ([ready[i][@"id"] isEqual:@"prowler"]) prowler = i; start(&a, 48000, 512); start(&b, 48000, 512); preset(&a, prowler); preset(&b, prowler); a.plays = b.plays = true; b.bpm = 80; Midi k[] = {{0, 0x90, 36, 110}}; play(&a, L, R, 96000, k, 1); play(&b, L2, R2, 96000, k, 1); d = apart(L, L2, 96000); CHECK("what moves with the beat follows the host's tempo", d > .05, "120 against 80: %.2f apart; the right one is held against the command line above", d);
    // A tempo changed on the way: no click, and from there it moves like one that was always at that tempo and place.
    a.bpm = 80; run(&a, L, R, 48000); double st = steepest(L, 48000), was = steepest(L2, 96000); CHECK("a tempo changed while a note rings does not click", st <= was * 1.3 && rms(L, 48000) > .01, "steepest step %.4f, else %.4f", st, was); stop(&a); stop(&b);
    start(&a, 48000, 512); start(&b, 48000, 512); preset(&a, prowler); preset(&b, prowler); a.plays = true; a.beat = 0; run(&a, L, R, 48000 * 2); a.beat = 33.25; b.plays = true; b.beat = 33.25; Midi k2[] = {{480, 0x90, 36, 110}}; play(&a, L, R, 48000, k2, 1); play(&b, L2, R2, 48000, k2, 1); CHECK("a jump in the song: as if it had begun there", apart(L, L2, 48000) == 0, "%g apart", apart(L, L2, 48000)); stop(&a); stop(&b);
    start(&a, 48000, 480); preset(&a, prowler); a.plays = true; a.cycle_from = 4; a.beat = 4; a.cycle_to = 6; midi(&a, 0x90, 36, 110, 0); run(&a, L, R, 48000 * 6); double turn = 0; for (int t = 1; t < 6; t++) turn = fmax(turn, steepest(L + 48000 * t - 600, 1200)); CHECK("a cycle turns under a held note without a click", turn <= steepest(L + 6000, 40000) * 1.3, "steepest step at the turns %.4f, else %.4f", turn, steepest(L + 6000, 40000)); stop(&a); }

  // 6. Another sound while notes ring
  { Host h; start(&h, 44100, 256); preset(&h, 0); double mostly = 0, natural = 0; int silent = 0; for (int i = 0; i < many; i++) { // each alone first
      for (int k = 0; k < 3; k++) midi(&h, 0x90, 48 + 5 * k, 90, 0); run(&h, L, R, 30000); natural = fmax(natural, fmax(steepest(L, 30000), steepest(R, 30000))); midi(&h, 0xb0, 120, 0, 0); run(&h, L, R, 2048); preset(&h, (i + 1) % many); run(&h, L, R, 2048); }
    int kinds[] = {1, 14, 15, 0, 18, 17, 1, 8, 4, 12, 13, 26}; double worst_step = 0; preset(&h, 1); for (int k = 0; k < 3; k++) midi(&h, 0x90, 48 + 5 * k, 90, 0); run(&h, L, R, 20000); float l0 = L[19999]; double alone = 0;
    for (int t = 1; t < 12; t++) { preset(&h, kinds[t]); run(&h, L, R, 20000); worst_step = fmax(worst_step, fmax(fabsf(L[0] - l0), steepest(L, 256))); mostly = fmax(mostly, steepest(L, 20000)); l0 = L[19999]; if (rms(L, 20000) < 1e-4) silent++; }
    (void)alone; CHECK("eleven changes under three held keys: the keys go on in the new sound, no click", silent == 0 && mostly <= natural * 1.05 && worst_step < natural * .5, "steepest step while one goes %.4f, anywhere %.4f; the sounds alone make %.4f", worst_step, mostly, natural); stop(&h); }

  // 7. Every knob of every sound
  { int main_ = 0, dead = 0, all = 0; NSMutableString *which = [NSMutableString string]; for (int i = 0; i < many; i++) { Host h; start(&h, 48000, 512); preset(&h, i); Par p[128]; int c = params(&h, p); NSDictionary *s = [NSJSONSerialization JSONObjectWithData:[ready[i][@"preset"] dataUsingEncoding:4] options:0 error:nil][@"sound"]; int few = (int)[s[@"main"] count]; NSArray *ks = [[s[@"kit"] allKeys] sortedArrayUsingComparator:^(id a, id b) { return [@([a intValue]) compare:@([b intValue])]; }]; int low = [ready[i][@"low"] intValue], high = [ready[i][@"high"] intValue];
      for (int k = 0; k < c; k++) { all++; for (int e = 0; e < 2; e++) { Host g; start(&g, 48000, 512); preset(&g, i); v_turn(&g, p[k].id, e ? p[k].high : p[k].low); g.plays = true; run(&g, L, R, 4096); Midi m2[24]; int q = 0; for (int x = 0; x < 6; x++) { int key = ks ? [ks[x % ks.count] intValue] : low + (high - low) * (x + 1) / 7; m2[q++] = (Midi){x * 12000, 0x90, key, 60 + 12 * x}; m2[q++] = (Midi){x * 12000 + (x % 2 ? 11000 : 14000), 0x80, key, 0}; } for (int a = 1; a < q; a++) for (int b = a; b > 0 && m2[b].at < m2[b - 1].at; b--) { Midi t = m2[b]; m2[b] = m2[b - 1]; m2[b - 1] = t; } play(&g, e ? L2 : L, e ? R2 : R, 96000, m2, q); stop(&g); }
        double d = fmax(apart(L, L2, 96000), apart(R, R2, 96000)); if (k < few) main_++; if (d < .003) { dead++; [which appendFormat:@" %@: %s %.4f", ready[i][@"id"], p[k].name, d]; } } stop(&h); }
    CHECK("every knob is heard", dead == 0, "%d knobs of 41 sounds, %d of them main ones, each at its lowest against its highest%s", all, main_, which.UTF8String); }
  printf("%d checks, %d bad\n", all_, bad); return bad != 0;
} }
