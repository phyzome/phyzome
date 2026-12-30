// The window: the sound's flower, its few knobs, and the way to other sounds.
#import "plug.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <pwd.h>

static NSColor *ink(void) { return [NSColor colorWithSRGBRed:.098 green:.098 blue:.125 alpha:1]; }
static NSColor *paper(void) { return [NSColor colorWithSRGBRed:.953 green:.933 blue:.890 alpha:1]; }
static NSColor *red(void) { return [NSColor colorWithSRGBRed:.722 green:.078 blue:.165 alpha:1]; }
static NSColor *soft(void) { return [NSColor colorWithSRGBRed:.353 green:.337 blue:.310 alpha:1]; }
static NSColor *line(void) { return [NSColor colorWithSRGBRed:.812 green:.784 blue:.729 alpha:1]; }
static NSDictionary *type(CGFloat size, NSFontWeight w, NSColor *c, NSTextAlignment a) { NSMutableParagraphStyle *s = [NSMutableParagraphStyle new]; s.alignment = a; s.lineBreakMode = NSLineBreakByTruncatingTail; return @{NSFontAttributeName: [NSFont systemFontOfSize:size weight:w], NSForegroundColorAttributeName: c, NSParagraphStyleAttributeName: s}; }

// ---- a knob

@class PhyzomeUnitView;
@interface PhyzomeUnitKnob : NSView { @public AudioUnitParameterID param; NSString *name, *less, *more, *unit; double low, high, start; BOOL logs, main, small, held, near; float shown; double place, from; __weak PhyzomeUnitView *owner; } @end
@interface PhyzomeUnitView : NSView <NSMenuDelegate> { @public Plug *p; }
- (void)turn:(PhyzomeUnitKnob *)k to:(double)place; - (void)tell:(PhyzomeUnitKnob *)k what:(AudioUnitEventType)t;
@end

@implementation PhyzomeUnitKnob
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (BOOL)mouseDownCanMoveWindow { return NO; }
- (double)spot:(double)v { double x = logs ? log(v / low) / log(high / low) : (v - low) / (high - low); return fmax(0, fmin(1, x)); }
- (double)value:(double)x { x = fmax(0, fmin(1, x)); return x <= 0 ? low : x >= 1 ? high : logs ? low * pow(high / low, x) : low + (high - low) * x; }
- (NSString *)said {
  double v = shown; if (!unit.length) return low < 0 ? [NSString stringWithFormat:@"%+.0f %%", v / fmax(fabs(low), fabs(high)) * 100] : [NSString stringWithFormat:@"%.0f %%", (v - low) / (high - low) * 100];
  if ([unit isEqual:@"ms"] && v >= 1000) return [NSString stringWithFormat:@"%.2f s", v / 1000];
  if ([unit isEqual:@"Hz"] && v >= 1000) return [NSString stringWithFormat:@"%.2f kHz", v / 1000];
  return [NSString stringWithFormat:v >= 100 ? @"%.0f %@" : v >= 10 ? @"%.1f %@" : @"%.2f %@", v, unit];
}
- (void)updateTrackingAreas { for (NSTrackingArea *a in self.trackingAreas) [self removeTrackingArea:a]; [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:self.bounds options:NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways owner:self userInfo:nil]]; [super updateTrackingAreas]; }
- (void)mouseEntered:(NSEvent *)e { near = YES; self.needsDisplay = YES; }
- (void)mouseExited:(NSEvent *)e { near = NO; self.needsDisplay = YES; }
- (void)resetCursorRects { [self addCursorRect:self.bounds cursor:NSCursor.resizeUpDownCursor]; }
- (void)drawRect:(NSRect)r {
  double w = self.bounds.size.width, R = small ? 19 : 31, cx = w / 2, cy = R + 9, x = [self spot:shown], a = (135 + 270 * x) * M_PI / 180, h = (135 + 270 * [self spot:start]) * M_PI / 180; BOOL lit = held || near;
  for (int s = 0; s < 2; s++) { NSBezierPath *b = [NSBezierPath bezierPath]; [b appendBezierPathWithArcWithCenter:NSMakePoint(cx, cy) radius:R startAngle:135 endAngle:s ? 135 + fmax(.1, 270 * x) : 405 clockwise:NO]; b.lineWidth = small ? 4 : 6; b.lineCapStyle = NSLineCapStyleRound; [(s ? red() : line()) set]; [b stroke]; }
  // Home, where a double click takes it.
  double o = R + (small ? 5 : 7); [soft() set]; [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(cx + cos(h) * o - 1.5, cy + sin(h) * o - 1.5, 3, 3)] fill];
  double d = R - (small ? 5 : 7) + (held ? 1 : 0); [ink() set]; [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(cx - d, cy - d, 2 * d, 2 * d)] fill];
  NSBezierPath *b = [NSBezierPath bezierPath]; [b moveToPoint:NSMakePoint(cx + cos(a) * d * .35, cy + sin(a) * d * .35)]; [b lineToPoint:NSMakePoint(cx + cos(a) * d * .78, cy + sin(a) * d * .78)]; b.lineWidth = small ? 2.5 : 3.5; b.lineCapStyle = NSLineCapStyleRound; [paper() set]; [b stroke];
  double y = cy + R + (small ? 2 : 3); [name drawInRect:NSMakeRect(0, y, w, 18) withAttributes:type(small ? 12 : 14, NSFontWeightSemibold, ink(), NSTextAlignmentCenter)];
  NSString *ends = less.length ? [NSString stringWithFormat:@"%@ – %@", less, more] : [self said]; [lit ? [self said] : ends drawInRect:NSMakeRect(0, y + (small ? 16 : 19), w, 16) withAttributes:type(small ? 10.5 : 11.5, lit ? NSFontWeightMedium : NSFontWeightRegular, lit ? red() : soft(), NSTextAlignmentCenter)];
}
- (void)mouseDown:(NSEvent *)e { held = YES; place = [self spot:shown]; from = e.locationInWindow.y; [owner tell:self what:kAudioUnitEvent_BeginParameterChangeGesture]; if (e.clickCount == 2) { place = [self spot:start]; [owner turn:self to:-1]; } self.needsDisplay = YES; }
// The whole way is 180 points up or down, as long as the hand likes; with Shift eight times as far.
- (void)mouseDragged:(NSEvent *)e { if (!held) return; double y = e.locationInWindow.y; place = fmax(0, fmin(1, place + (y - from) / (e.modifierFlags & NSEventModifierFlagShift ? 1440 : 180))); from = y; [owner turn:self to:place]; }
- (void)mouseUp:(NSEvent *)e { if (held) [owner tell:self what:kAudioUnitEvent_EndParameterChangeGesture]; held = NO; self.needsDisplay = YES; }
- (BOOL)isAccessibilityElement { return YES; }
- (NSAccessibilityRole)accessibilityRole { return NSAccessibilitySliderRole; }
- (NSString *)accessibilityLabel { return name; }
- (id)accessibilityValue { return [self said]; }
- (BOOL)step:(double)d { [owner tell:self what:kAudioUnitEvent_BeginParameterChangeGesture]; [owner turn:self to:[self spot:shown] + d]; [owner tell:self what:kAudioUnitEvent_EndParameterChangeGesture]; return YES; }
- (BOOL)accessibilityPerformIncrement { return [self step:.05]; }
- (BOOL)accessibilityPerformDecrement { return [self step:-.05]; }
@end

// ---- a button in the same ink, and the place the knobs lie in, counted from the top

@interface PhyzomeUnitButton : NSButton @end
@implementation PhyzomeUnitButton
- (void)drawRect:(NSRect)r {
  BOOL down = self.isHighlighted; NSBezierPath *b = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 1, 1) xRadius:8 yRadius:8]; b.lineWidth = 1.5;
  if (down) { [ink() set]; [b fill]; } else { [ink() set]; [b stroke]; }
  NSDictionary *a = type(self.font.pointSize, NSFontWeightSemibold, down ? paper() : ink(), NSTextAlignmentCenter); double h = [self.title sizeWithAttributes:a].height; [self.title drawInRect:NSMakeRect(4, (self.bounds.size.height - h) / 2 - (self.isFlipped ? 1 : -1), self.bounds.size.width - 8, h) withAttributes:a];
  if (self.window.firstResponder == self) { [red() set]; [[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 3, 3) xRadius:6 yRadius:6] stroke]; }
}
@end
@interface PhyzomeUnitArea : NSView @end
@implementation PhyzomeUnitArea
- (BOOL)isFlipped { return YES; }
@end

// ---- files

static NSString *own_sounds(void) { const char *t = getenv("PHYZOME_SOUNDS"); if (t) return @(t); /* for the test */ struct passwd *w = getpwuid(getuid()); return [@(w ? w->pw_dir : "/") stringByAppendingPathComponent:@"Music/PHYZOME Sounds"]; } // the real home, also inside a host's sandbox
static NSString *read_file(NSString *path, NSString **why) {
  NSString *real = path.stringByResolvingSymlinksInPath; NSDictionary *a = [NSFileManager.defaultManager attributesOfItemAtPath:real error:nil];
  if (![a.fileType isEqual:NSFileTypeRegular]) { *why = @"the Mac does not let this plugin read it. Put it into Music > PHYZOME Sounds"; return nil; }
  if (a.fileSize > 40960) { *why = @"the file is too large for a sound"; return nil; }
  NSData *d = [NSData dataWithContentsOfFile:real]; if (!d) { *why = @"the Mac does not let this plugin read it. Put it into Music > PHYZOME Sounds"; return nil; }
  NSString *t = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding]; if (!t) *why = @"it is no PHYZOME sound"; return t;
}
static BOOL may_be(NSString *name) { NSString *e = name.pathExtension.lowercaseString; return [e isEqual:@"phyzome"] || [e isEqual:@"json"]; }
static NSArray<NSDictionary *> *own_list(void) { // {title, path}
  NSMutableArray *all = [NSMutableArray array]; NSString *dir = own_sounds(), *why;
  for (NSString *f in [[NSFileManager.defaultManager contentsOfDirectoryAtPath:dir error:nil] sortedArrayUsingSelector:@selector(localizedStandardCompare:)]) {
    if (!may_be(f) || [f hasPrefix:@"."] || all.count == 200) continue;
    NSString *path = [dir stringByAppendingPathComponent:f], *t = read_file(path, &why); id o = t ? [NSJSONSerialization JSONObjectWithData:[t dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil] : nil; if (![o isKindOfClass:NSDictionary.class]) continue;
    id a = o[@"theirs"], b = o[@"sound"], title = [a isKindOfClass:NSDictionary.class] ? a[@"title"] : [b isKindOfClass:NSDictionary.class] ? b[@"title"] : nil; if (!b) continue;
    [all addObject:@{@"title": [title isKindOfClass:NSString.class] && [title length] ? title : f.stringByDeletingPathExtension, @"path": path}];
  }
  return all;
}
static BOOL keep_file(NSString *text, NSString *path) { // a copy in the own folder; never over another file
  NSFileManager *m = NSFileManager.defaultManager; NSString *dir = own_sounds(), *why, *name = path.lastPathComponent.stringByDeletingPathExtension, *ext = path.pathExtension; if (![m createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil]) return NO;
  for (NSString *f in [m contentsOfDirectoryAtPath:dir error:nil]) if (may_be(f) && [read_file([dir stringByAppendingPathComponent:f], &why) isEqual:text]) return YES;
  for (int i = 1; i < 1000; i++) { NSString *to = [dir stringByAppendingPathComponent:i == 1 ? [name stringByAppendingPathExtension:ext] : [NSString stringWithFormat:@"%@ %d.%@", name, i, ext]]; if (![m fileExistsAtPath:to]) return [[text dataUsingEncoding:NSUTF8StringEncoding] writeToFile:to options:NSDataWritingWithoutOverwriting error:nil]; }
  return NO;
}

// ---- the window

#define WIDE 780
#define HIGH 440
#define SPLIT 356
@implementation PhyzomeUnitView {
  NSMutableArray<PhyzomeUnitKnob *> *knobs; NSView *area; NSButton *more, *open, *back_, *on_; NSTimer *clock; NSString *said, *title, *maker, *ready, *kind; BOOL bad, over, others; int pressed;
  UInt32 number, asked; double last, on; PhyzomeUnitEar *ear; Flower is, goal; BOOL flowers, moves, stale; dispatch_queue_t work; float key; // pressed: the key the flower plays, or -1
}
- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (NSButton *)button:(NSString *)t at:(NSRect)r does:(SEL)s { NSButton *b = [PhyzomeUnitButton buttonWithTitle:t target:self action:s]; b.frame = r; b.bordered = NO; b.font = [NSFont systemFontOfSize:13]; [self addSubview:b]; return b; }
- (instancetype)initWithPlug:(Plug *)plug {
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, WIDE, HIGH)])) return nil;
  p = plug_hold(plug); ear = [PhyzomeUnitEar new]; knobs = [NSMutableArray array]; said = @""; pressed = -1; work = dispatch_queue_create("phyzome window", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INITIATED, 0));
  self.appearance = [NSAppearance appearanceNamed:NSAppearanceNameAqua];
  area = [[PhyzomeUnitArea alloc] initWithFrame:NSMakeRect(SPLIT, 20, WIDE - SPLIT - 20, 300)]; [self addSubview:area];
  back_ = [self button:@"‹" at:NSMakeRect(WIDE - 104, 22, 38, 28) does:@selector(before:)]; on_ = [self button:@"›" at:NSMakeRect(WIDE - 58, 22, 38, 28) does:@selector(after:)]; back_.accessibilityLabel = @"Sound before"; on_.accessibilityLabel = @"Next sound";
  more = [self button:@"More" at:NSMakeRect(SPLIT + 4, HIGH - 48, 110, 30) does:@selector(others:)]; open = [self button:@"Open a sound…" at:NSMakeRect(WIDE - 170, HIGH - 48, 150, 30) does:@selector(choose:)];
  [self registerForDraggedTypes:@[NSPasteboardTypeFileURL]]; [self read]; return self;
}
- (void)dealloc { [clock invalidate]; plug_drop(p); }
- (void)read { // what is open now
  os_unfair_lock_lock(&p->table); Sound *s = p->shown; number = s->number; title = @(s->title); maker = @(s->maker); ready = @(s->ready); int n = s->knobs; Knob *k = malloc(sizeof s->knob); memcpy(k, s->knob, sizeof s->knob); NSString *preset = @(s->preset); os_unfair_lock_unlock(&p->table);
  kind = @""; for (NSDictionary *r in phyzome_ready()) if ([r[@"id"] isEqual:ready]) kind = r[@"kind"];
  const char *t = preset.UTF8String; key = E.key(t, strlen(t)); [knobs removeAllObjects];
  for (int i = 0; i < n; i++) { PhyzomeUnitKnob *v = [PhyzomeUnitKnob new]; v->owner = self; v->param = k[i].param; v->name = @(k[i].name); v->less = @(k[i].less); v->more = @(k[i].more); v->unit = @(k[i].unit); v->low = k[i].low; v->high = k[i].high; v->start = k[i].start; v->logs = k[i].logs; v->main = k[i].main > 0; v->shown = atomic_load(&k[i].value); [knobs addObject:v]; }
  free(k); [self lay]; [self bloom]; self.needsDisplay = YES;
}
- (void)lay {
  for (NSView *v in area.subviews.copy) [v removeFromSuperview];
  NSMutableArray *a = [NSMutableArray array], *b = [NSMutableArray array]; for (PhyzomeUnitKnob *k in knobs) [k->main ? a : b addObject:k];
  if (!b.count) others = NO;
  if (!a.count && b.count) others = YES;
  NSArray *all = others ? b : a; BOOL few = all.count <= 6; int cols = few ? 3 : 4; double w = area.bounds.size.width / cols, h = few ? 138 : 88, top = 88; NSUInteger rows = (all.count + cols - 1) / cols;
  // Thirty-four at most lie behind "More"; more than three rows get narrower.
  if (rows > 3) { cols = 6; w = area.bounds.size.width / cols; rows = (all.count + cols - 1) / cols; h = MIN(88, 270. / rows); }
  area.frame = NSMakeRect(SPLIT, top, area.frame.size.width, HIGH - 54 - top);
  for (NSUInteger i = 0; i < all.count; i++) { PhyzomeUnitKnob *k = all[i]; k->small = !few; k.needsDisplay = YES; k.frame = NSMakeRect((i % cols) * w, (i / cols) * h, w, few ? 124 : MIN(h, 86)); [area addSubview:k]; }
  more.title = others ? @"Main knobs" : [NSString stringWithFormat:@"More (%lu)", (unsigned long)b.count]; more.hidden = !b.count || !a.count; more.accessibilityLabel = others ? @"Main knobs" : @"More knobs";
}
- (void)others:(id)x { others = !others; [self lay]; self.needsDisplay = YES; }
- (void)say:(NSString *)t bad:(BOOL)b { said = t; bad = b; self.needsDisplay = YES; }

// ---- knobs
- (void)tell:(PhyzomeUnitKnob *)k what:(AudioUnitEventType)t { if (atomic_load(&p->closed)) return; AudioUnitEvent e = {.mEventType = t}; e.mArgument.mParameter = (AudioUnitParameter){p->me, k->param, kAudioUnitScope_Global, 0}; AUEventListenerNotify(NULL, NULL, &e); }
- (void)turn:(PhyzomeUnitKnob *)k to:(double)x { float v = x < 0 ? k->start : [k value:x]; if (unit_turn(p, k->param, v, 0)) return; k->shown = v; k.needsDisplay = YES; [self tell:k what:kAudioUnitEvent_ParameterValueChange]; [self bloom]; }

// ---- the flower
- (void)bloom { // its picture for how the knobs stand; asked for again while one is on its way, once more after it
  if (moves) { stale = YES; return; }
  os_unfair_lock_lock(&p->table); Sound *s = p->shown; NSString *preset = @(s->preset), *set = sound_turned(s, false); os_unfair_lock_unlock(&p->table);
  moves = YES; __weak PhyzomeUnitView *me = self;
  dispatch_async(work, ^{ Flower f; BOOL ok = flower_of(preset, set, &f); NSData *d = [NSData dataWithBytes:&f length:sizeof f]; dispatch_async(dispatch_get_main_queue(), ^{ [me bloomed:ok ? d : nil]; }); });
}
- (void)bloomed:(NSData *)d { moves = NO; if (d) { [d getBytes:&goal length:sizeof goal]; if (!flowers || goal.petals != is.petals) is = goal; flowers = YES; self.needsDisplay = YES; } if (stale) { stale = NO; [self bloom]; } }
- (void)viewDidMoveToWindow {
  [clock invalidate]; clock = nil; if (!self.window) { [self up]; return; }
  __weak PhyzomeUnitView *me = self; last = CACurrentMediaTime(); clock = [NSTimer timerWithTimeInterval:1 / 60. repeats:YES block:^(NSTimer *t) { double now = CACurrentMediaTime(); PhyzomeUnitView *v = me; if (v) { double dt = fmin(.1, now - v->last); v->last = now; [v tick:dt]; } }];
  [NSRunLoop.mainRunLoop addTimer:clock forMode:NSRunLoopCommonModes];
}
- (void)tick:(double)dt {
  if (atomic_load(&p->closed)) { [clock invalidate]; clock = nil; return; }
  os_unfair_lock_lock(&p->table); UInt32 n = p->shown->number; float v[KNOBS]; int c = p->shown->knobs; if (n == number) for (int i = 0; i < c; i++) v[i] = atomic_load(&p->shown->knob[i].value); os_unfair_lock_unlock(&p->table);
  if (n != number) { [self read]; return; } // the host brought another sound
  BOOL turned = NO; for (int i = 0; i < c && i < (int)knobs.count; i++) if (knobs[i]->shown != v[i] && !knobs[i]->held) { knobs[i]->shown = v[i]; knobs[i].needsDisplay = YES; turned = YES; } // automation
  if (turned) [self bloom];
  float loud = [ear listen:p seconds:dt]; double to = loud > .0004 ? 1 : 0, was = on; on += (to - on) * (1 - exp(-dt / (to ? .06 : .35))); if (on < .004) on = 0; if (on > .996) on = 1;
  BOOL grows = NO; for (int i = 0; i < 188; i++) { float d = goal.n[i] - is.n[i]; if (fabsf(d) > .3f) { is.n[i] += d * (1 - expf(-dt / .07)); grows = YES; } else is.n[i] = goal.n[i]; }
  if (on > 0 || was > 0 || grows) [self setNeedsDisplayInRect:NSMakeRect(0, 70, SPLIT, HIGH - 70)];
}
- (NSPoint)middle { return NSMakePoint(SPLIT / 2, 232); }
- (void)up { if (pressed >= 0) play_queue(p, (Event){0, UP, pressed, 0}); pressed = -1; } // the one that was pressed: the host may have brought another sound with another key since
- (BOOL)title:(NSPoint)q { return NSPointInRect(q, NSMakeRect(SPLIT, 16, WIDE - SPLIT - 112, 46)); }
- (void)mouseDown:(NSEvent *)e {
  NSPoint q = [self convertPoint:e.locationInWindow fromView:nil], c = self.middle;
  if ([self title:q]) { [self unfold]; return; }
  if (hypot(q.x - c.x, q.y - c.y) < 156 && atomic_load(&p->ready)) { [self up]; pressed = (int)fmaxf(0, fminf(127, roundf(key))); play_queue(p, (Event){0, DOWN, pressed, 100}); } // the flower plays its own note
}
- (void)mouseUp:(NSEvent *)e { [self up]; }
- (void)resetCursorRects { [self addCursorRect:NSMakeRect(SPLIT, 16, WIDE - SPLIT - 112, 46) cursor:NSCursor.pointingHandCursor]; NSPoint c = self.middle; [self addCursorRect:NSMakeRect(c.x - 150, c.y - 150, 300, 300) cursor:NSCursor.pointingHandCursor]; }
- (void)drawRect:(NSRect)r {
  [paper() set]; NSRectFill(r); CGContextRef g = NSGraphicsContext.currentContext.CGContext; NSPoint c = self.middle;
  if (flowers) flower_draw(g, &is, c, 156, on, ear);
  if (r.origin.x + r.size.width > SPLIT || r.origin.y < 70) {
    [self sign:NSMakePoint(42, 38) size:36]; [@"PHYZOME" drawAtPoint:NSMakePoint(68, 25) withAttributes:type(21, NSFontWeightBold, ink(), NSTextAlignmentLeft)];
    NSDictionary *a = type(25, NSFontWeightBold, ink(), NSTextAlignmentLeft); double w = fmin([title sizeWithAttributes:a].width, WIDE - SPLIT - 146); [title drawInRect:NSMakeRect(SPLIT + 6, 20, w + 2, 32) withAttributes:a];
    NSBezierPath *b = [NSBezierPath bezierPath]; double x = SPLIT + w + 16, y = 34; [b moveToPoint:NSMakePoint(x, y)]; [b lineToPoint:NSMakePoint(x + 6, y + 6)]; [b lineToPoint:NSMakePoint(x + 12, y)]; b.lineWidth = 2.5; b.lineCapStyle = NSLineCapStyleRound; b.lineJoinStyle = NSLineJoinStyleRound; [red() set]; [b stroke];
    NSString *under = said.length ? said : maker.length ? [@"by " stringByAppendingString:maker] : kind; [under drawWithRect:NSMakeRect(SPLIT + 7, 53, WIDE - SPLIT - 27, 32) options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingTruncatesLastVisibleLine attributes:({ NSMutableDictionary *t = type(12, NSFontWeightRegular, said.length && bad ? red() : soft(), NSTextAlignmentLeft).mutableCopy; NSMutableParagraphStyle *s = [t[NSParagraphStyleAttributeName] mutableCopy]; s.lineBreakMode = NSLineBreakByWordWrapping; t[NSParagraphStyleAttributeName] = s; t; }) context:nil];
  }
  if (r.origin.y + r.size.height > HIGH - 40) [@"Press the flower to hear it" drawInRect:NSMakeRect(0, HIGH - 34, SPLIT, 16) withAttributes:type(11.5, NSFontWeightRegular, soft(), NSTextAlignmentCenter)];
#ifdef FOOT
  if (r.origin.y + r.size.height > HIGH - 16) [FOOT drawInRect:NSMakeRect(SPLIT + 7, HIGH - 16, WIDE - SPLIT - 27, 13) withAttributes:type(8.5, NSFontWeightRegular, soft(), NSTextAlignmentLeft)];
#endif
  if (over) { [red() set]; NSBezierPath *b = [NSBezierPath bezierPathWithRect:NSInsetRect(self.bounds, 3, 3)]; b.lineWidth = 5; [b stroke]; }
}
// The sign of PHYZOME: twelve petals, a face, two eyes, a mouth.
- (void)sign:(NSPoint)c size:(double)s {
  double k = s / 50; void (^stroke)(double, double, double, double, double, NSColor *) = ^(double x, double y, double u, double v, double w, NSColor *n) { NSBezierPath *b = [NSBezierPath bezierPath]; [b moveToPoint:NSMakePoint(c.x + x * k, c.y + y * k)]; [b lineToPoint:NSMakePoint(c.x + u * k + .001, c.y + v * k)]; b.lineWidth = w * k; b.lineCapStyle = NSLineCapStyleRound; [n set]; [b stroke]; };
  for (int i = 0; i < 12; i++) { double a = i * M_PI / 6; stroke(sin(a) * 11.1, -cos(a) * 11.1, sin(a) * 18.9, -cos(a) * 18.9, 12.2, ink()); }
  stroke(0, 0, 0, 0, 27.6, paper()); stroke(-4.2, -4.45, -4.2, -1.35, 2.9, ink()); stroke(4.2, -4.45, 4.2, -1.35, 2.9, ink());
  for (int i = 0; i < 10; i++) { double u = i / 10., w = (i + 1) / 10.; stroke(-7 + 14 * u, 3 + 18 * u * (1 - u), -7 + 14 * w, 3 + 18 * w * (1 - w), 1.9, ink()); }
}

// ---- other sounds
- (NSMenu *)list {
  NSMenu *m = [NSMenu new]; m.autoenablesItems = NO; NSMenu *in = nil; NSString *at = nil;
  for (NSDictionary *r in phyzome_ready()) {
    if (![r[@"kind"] isEqual:at]) { at = r[@"kind"]; NSMenuItem *i = [m addItemWithTitle:at action:nil keyEquivalent:@""]; i.submenu = in = [NSMenu new]; if ([at isEqual:kind]) i.state = NSControlStateValueMixed; }
    NSMenuItem *i = [in addItemWithTitle:r[@"title"] action:@selector(ready:) keyEquivalent:@""]; i.target = self; i.representedObject = r; if ([r[@"id"] isEqual:ready]) i.state = NSControlStateValueOn;
  }
  [m addItem:NSMenuItem.separatorItem]; [NSFileManager.defaultManager createDirectoryAtPath:own_sounds() withIntermediateDirectories:YES attributes:nil error:nil];
  NSMenuItem *y = [m addItemWithTitle:@"Your sounds" action:nil keyEquivalent:@""]; y.submenu = [NSMenu new]; NSArray *own = own_list();
  for (NSDictionary *o in own) { NSMenuItem *i = [y.submenu addItemWithTitle:o[@"title"] action:@selector(own:) keyEquivalent:@""]; i.target = self; i.representedObject = o; if (!ready.length && [o[@"title"] isEqual:title]) i.state = NSControlStateValueOn; }
  if (!own.count) [y.submenu addItemWithTitle:@"None yet: drop a file onto this window" action:nil keyEquivalent:@""].enabled = NO;
  [y.submenu addItem:NSMenuItem.separatorItem]; NSMenuItem *f = [y.submenu addItemWithTitle:@"Show in Finder" action:@selector(show:) keyEquivalent:@""]; f.target = self;
  NSMenuItem *o = [m addItemWithTitle:@"Open a sound…" action:@selector(choose:) keyEquivalent:@""]; o.target = self; return m;
}
- (void)unfold { [[self list] popUpMenuPositioningItem:nil atLocation:NSMakePoint(SPLIT + 4, 58) inView:self]; }
- (void)show:(id)x { [NSWorkspace.sharedWorkspace openURL:[NSURL fileURLWithPath:own_sounds()]]; }
- (BOOL)take:(NSDictionary *)what { asked++; NSString *why = nil; if (!plug_take(p, what, &why)) { [self say:[NSString stringWithFormat:@"Not opened: %@.", why] bad:YES]; return NO; } said = @""; [self read]; unit_changed(p); return YES; }
- (void)ready:(NSMenuItem *)i { NSDictionary *r = i.representedObject; [self take:@{@"preset": r[@"preset"], @"title": r[@"title"], @"gain": r[@"gain"], @"ready": r[@"id"]}]; }
- (void)step:(int)d { NSArray *all = phyzome_ready(); NSUInteger at = [all indexOfObjectPassingTest:^BOOL(NSDictionary *r, NSUInteger i, BOOL *s) { return [r[@"id"] isEqual:self->ready]; }]; NSInteger n = all.count, i = at == NSNotFound ? (d > 0 ? 0 : n - 1) : ((NSInteger)at + d + n) % n; NSMenuItem *m = [NSMenuItem new]; m.representedObject = all[i]; [self ready:m]; }
- (void)before:(id)x { [self step:-1]; }
- (void)after:(id)x { [self step:1]; }
- (void)own:(NSMenuItem *)i { [self bring:[NSURL fileURLWithPath:i.representedObject[@"path"]] keep:NO]; }
- (void)choose:(id)x {
  NSOpenPanel *o = [NSOpenPanel openPanel]; UTType *t = [UTType typeWithFilenameExtension:@"phyzome"]; o.allowedContentTypes = t ? @[t, UTTypeJSON] : @[UTTypeJSON]; o.message = @"Choose a sound: a file from PHYZOME Studio, from the command line or one that somebody sent you";
  [o beginWithCompletionHandler:^(NSModalResponse r) { if (r == NSModalResponseOK) [self bring:o.URL keep:YES]; }];
}
// A stranger's sound is played through once, unheard, before anybody hears it. That takes a second or two and happens beside the window.
- (void)bring:(NSURL *)u keep:(BOOL)keep {
  BOOL in = [u startAccessingSecurityScopedResource]; NSString *why = nil, *text = may_be(u.lastPathComponent) ? read_file(u.path, &why) : nil; if (in) [u stopAccessingSecurityScopedResource]; // a host's helper may not read Downloads or the desktop without this
  UInt32 mine = ++asked; if (!text) { [self say:[NSString stringWithFormat:@"Not opened: %@.", why ?: @"it is no PHYZOME sound"] bad:YES]; return; }
  [self say:@"Listening to it first, unheard…" bad:NO]; __weak PhyzomeUnitView *me = self; NSString *path = u.path;
  dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ NSDictionary *o = phyzome_try(text); dispatch_async(dispatch_get_main_queue(), ^{ [me tried:o text:text path:path keep:keep number:mine]; }); });
}
- (void)tried:(NSDictionary *)o text:(NSString *)text path:(NSString *)path keep:(BOOL)keep number:(UInt32)mine {
  if (mine != asked || atomic_load(&p->closed)) return; // something else was chosen in the meantime
  if (o[@"why"]) { [self say:[NSString stringWithFormat:@"Not opened: %@.", o[@"why"]] bad:YES]; return; }
  if ([self take:o] && keep && !keep_file(text, path)) [self say:@"Opened, but it could not be added to your sounds." bad:NO];
}
- (NSURL *)dropped:(id<NSDraggingInfo>)i { NSArray *u = [i.draggingPasteboard readObjectsForClasses:@[NSURL.class] options:@{NSPasteboardURLReadingFileURLsOnlyKey: @YES}]; return u.count == 1 && may_be([u.firstObject lastPathComponent]) ? u.firstObject : nil; }
- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)i { over = [self dropped:i] != nil; self.needsDisplay = YES; return over ? NSDragOperationCopy : NSDragOperationNone; }
- (void)draggingExited:(id<NSDraggingInfo>)i { over = NO; self.needsDisplay = YES; }
- (BOOL)performDragOperation:(id<NSDraggingInfo>)i { over = NO; self.needsDisplay = YES; NSURL *u = [self dropped:i]; if (u) [self bring:u keep:YES]; return u != nil; }
@end

@interface PhyzomeUnitWindow : NSObject <AUCocoaUIBase> @end
@implementation PhyzomeUnitWindow
- (unsigned)interfaceVersion { return 0; }
- (NSString *)description { return @"PHYZOME"; }
- (NSView *)uiViewForAudioUnit:(AudioUnit)u withSize:(NSSize)s { Plug *p = NULL; UInt32 n = sizeof p; return AudioUnitGetProperty(u, PLUG_POINTER, kAudioUnitScope_Global, 0, &p, &n) || !p ? nil : [[PhyzomeUnitView alloc] initWithPlug:p]; }
@end
