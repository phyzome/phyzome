// The Audio Unit and the VST3 in one program: every sound, note for note, number for number.   both_test PHYZOME.component PHYZOME.vst3
// The host of the Audio Unit is that of its own tests.
#include "../unit/host.h"
#include "v.h"
#include <mach-o/dyld.h>
static float A[2][300000], B[2][300000];
int main(int argc, char **argv) { @autoreleasepool {
  comp = put_in(@(argv[1])); if (!v_load(@(argv[2]))) return 2;
  NSArray *ready = [NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:[@(argv[2]) stringByAppendingPathComponent:@"Contents/Resources/ready.json"]] options:0 error:nil]; int same = 0, all = 0, parts = 0, off = 0; double worst = 0; NSMutableString *no = [NSMutableString string];
  for (int i = 0; i < (int)ready.count; i++) for (int q = 0; q < 3; q++) {
    double rate = (double[]){48000, 44100, 96000}[q]; Host a; VHost b; start(&a, rate, 512); v_start(&b, rate, 512); preset(&a, i); NSDictionary *o = @{@"preset": ready[i][@"preset"], @"title": ready[i][@"title"], @"gain": ready[i][@"gain"], @"ready": ready[i][@"id"]};
    NSData *d = [NSJSONSerialization dataWithJSONObject:o options:0 error:nil]; NSMutableData *m = [NSMutableData dataWithBytes:"PHYZOME1" length:8]; uint32_t n = (uint32_t)d.length; [m appendBytes:&n length:4]; [m appendData:d]; v_restore(&b, m);
    // The knobs have the same numbers, names, ends and homes.
    Par p[128]; VPar w[128]; int c = params(&a, p), e = v_params(&b, w); for (int k = 0; k < MAX(c, e); k++) { parts++; if (c != e || p[k].id != w[k].id || p[k].low != w[k].low || p[k].high != w[k].high || p[k].start != w[k].start || strcmp(p[k].name, w[k].name)) off++; }
    a.plays = b.plays = true; a.beat = b.beat = 3.7; a.bpm = b.bpm = 104.5; Midi k[] = {{777, 0x90, 45, 100}, {9000, 0x90, 52, 61}, {20011, 0xe0, 0, 100}, {30000, 0x80, 45, 0}, {40000, 0xb0, 64, 127}, {50001, 0x80, 52, 0}, {60000, 0xe0, 0, 64}, {70000, 0xb0, 64, 0}, {80000, 0x90, 60, 127}, {90000, 0x80, 60, 0}, {100000, 0x90, 36, 3}, {110000, 0xb0, 123, 0}, {120000, 0x90, 48, 90}, {130000, 0xb0, 120, 0}, {135000, 0x90, 55, 90}, {137000, 0x90, 38, 90}, {139000, 0x90, 42, 90}, {141000, 0x90, 49, 90}}; // the last three for the sounds that are only a snare, hats or cymbals
    int x = 0; for (size_t at = 0; at < 150016; at += 512) { while (x < 18 && k[x].at < at + 512) { midi(&a, k[x].a, k[x].b, k[x].c, (UInt32)(k[x].at - at)); v_midi(&b, k[x].a, k[x].b, k[x].c, (UInt32)(k[x].at - at)); x++; }
      if (at % 10240 == 0 && c) { int z = (int)(at / 10240) % c; float v = p[z].low + (p[z].high - p[z].low) * (float)(at % 7 + 1) / 8; AudioUnitSetParameter(a.u, p[z].id, 0, 0, v, 0); v_turn(&b, p[z].id, v); }
      run(&a, A[0] + at, A[1] + at, 512); v_slice(&b, 512, B[0] + at, B[1] + at); b.beat += 512 * b.bpm / 60 / rate; b.at += 512; }
    double f = fmax(apart(A[0], B[0], 150016), apart(A[1], B[1], 150016)); worst = fmax(worst, f); all++; if (!f && rms(A[0], 150016) > 1e-4 && !b.e) same++; else [no appendFormat:@" %@ at %g: %g", ready[i][@"id"], rate, f]; stop(&a); v_stop(&b); }
  CHECK("the same knobs in both", !off && parts > 600, "%d looked at: number, name, ends and home", parts);
  CHECK("the same sound in both", same == all, "%d of %d: 41 sounds at 48, 44.1 and 96 kHz with keys, wheel, pedal, knobs, tempo and song place; largest difference %g%s", same, all, worst, no.UTF8String);
  int engines = 0; for (uint32_t i = 0; i < _dyld_image_count(); i++) if (strstr(_dyld_get_image_name(i), "/engine.dylib")) engines++; CHECK("each has its own engine, and no name is there twice", engines == 2 && NSClassFromString(@"PhyzomeUnitView") && NSClassFromString(@"Phyzome3View") && [NSBundle bundleForClass:NSClassFromString(@"PhyzomeUnitView")] != [NSBundle bundleForClass:NSClassFromString(@"Phyzome3View")]);
  printf("%d checks, %d bad\n", all_, bad); return bad != 0;
} }
