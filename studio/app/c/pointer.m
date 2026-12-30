// The pointers of the Mac that the toolkit does not know: open and closed hand, cross, plus, and pencil, scissors and eraser of our own.
//
// One view lies in the picture's view, sees no press and draws nothing. Over it the system shows the pointer it is
// given, puts it on when the mouse comes and takes it off when the mouse goes.
//
// The toolkit wants the pointer too: each time the system says `cursorUpdate:` to the picture's view, it puts its own
// plain arrow on. So that message is answered here as long as we want another pointer, and with every picture it is
// looked at whether the pointer is still the one we want. Told once is not enough.
#import <AppKit/AppKit.h>
#import <QuartzCore/CAMetalLayer.h>
#import <objc/runtime.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// As app/src/window_buttons.blood counts them.
enum { ARROW, FINGER, SIDEWAYS, UPDOWN, CROSS, OPEN, CLOSED, PLUS, PENCIL, SCISSORS, ERASER };

// Black with a light edge, so that it is seen on light and dark. The tip, lower left, is the point that counts.
static NSCursor *pencil(void) {
    static NSCursor *c;
    if (c) return c;
    NSImage *image = [NSImage imageWithSize:NSMakeSize(24, 24) flipped:NO drawingHandler:^BOOL(NSRect r) {
        (void)r;
        NSBezierPath *body = [NSBezierPath bezierPath];
        [body moveToPoint:NSMakePoint(2.5, 2.5)];
        [body lineToPoint:NSMakePoint(4.2, 8.4)];
        [body lineToPoint:NSMakePoint(15.4, 19.6)];
        [body lineToPoint:NSMakePoint(19.6, 15.4)];
        [body lineToPoint:NSMakePoint(8.4, 4.2)];
        [body closePath];
        body.lineJoinStyle = NSLineJoinStyleRound;
        body.lineWidth = 3.0;
        [NSColor.whiteColor setStroke];
        [body stroke];
        [NSColor.blackColor setFill];
        [body fill];
        // Where the wood begins, and where the end is held.
        NSBezierPath *lines = [NSBezierPath bezierPath];
        [lines moveToPoint:NSMakePoint(4.9, 8.0)];
        [lines lineToPoint:NSMakePoint(8.0, 4.9)];
        [lines moveToPoint:NSMakePoint(12.9, 17.1)];
        [lines lineToPoint:NSMakePoint(17.1, 12.9)];
        lines.lineWidth = 1.0;
        [lines stroke];
        return YES;
    }];
    c = [[NSCursor alloc] initWithImage:image hotSpot:NSMakePoint(2.5, 21.5)];
    return c;
}

// Two blades up, two rings down. The point that counts lies between the tips.
static NSCursor *scissors(void) {
    static NSCursor *c;
    if (c) return c;
    NSImage *image = [NSImage imageWithSize:NSMakeSize(24, 24) flipped:NO drawingHandler:^BOOL(NSRect r) {
        (void)r;
        NSBezierPath *p = [NSBezierPath bezierPath];
        [p moveToPoint:NSMakePoint(7.5, 21.5)];
        [p lineToPoint:NSMakePoint(14.6, 8.6)];
        [p moveToPoint:NSMakePoint(16.5, 21.5)];
        [p lineToPoint:NSMakePoint(9.4, 8.6)];
        [p appendBezierPathWithOvalInRect:NSMakeRect(4.8, 3.2, 5.6, 5.6)];
        [p appendBezierPathWithOvalInRect:NSMakeRect(13.6, 3.2, 5.6, 5.6)];
        p.lineCapStyle = NSLineCapStyleRound;
        p.lineWidth = 4.6;
        [NSColor.whiteColor setStroke];
        [p stroke];
        p.lineWidth = 2.0;
        [NSColor.blackColor setStroke];
        [p stroke];
        return YES;
    }];
    c = [[NSCursor alloc] initWithImage:image hotSpot:NSMakePoint(12, 5)];
    return c;
}

// A rubber held aslant; its lower left corner is the point that counts.
static NSCursor *eraser(void) {
    static NSCursor *c;
    if (c) return c;
    NSImage *image = [NSImage imageWithSize:NSMakeSize(24, 24) flipped:NO drawingHandler:^BOOL(NSRect r) {
        (void)r;
        NSBezierPath *body = [NSBezierPath bezierPath];
        [body moveToPoint:NSMakePoint(3.0, 7.5)];
        [body lineToPoint:NSMakePoint(13.5, 18.0)];
        [body lineToPoint:NSMakePoint(19.5, 12.0)];
        [body lineToPoint:NSMakePoint(9.0, 1.5)];
        [body closePath];
        body.lineJoinStyle = NSLineJoinStyleRound;
        body.lineWidth = 3.4;
        [NSColor.whiteColor setStroke];
        [body stroke];
        [NSColor.blackColor setFill];
        [body fill];
        // The end that rubs is light.
        NSBezierPath *end = [NSBezierPath bezierPath];
        [end moveToPoint:NSMakePoint(4.6, 7.5)];
        [end lineToPoint:NSMakePoint(7.6, 10.5)];
        [end lineToPoint:NSMakePoint(12.0, 6.1)];
        [end lineToPoint:NSMakePoint(9.0, 3.1)];
        [end closePath];
        [NSColor.whiteColor setFill];
        [end fill];
        return YES;
    }];
    c = [[NSCursor alloc] initWithImage:image hotSpot:NSMakePoint(6, 20)];
    return c;
}

static NSCursor *cursor_of(uint64_t kind) {
    switch (kind) {
        case FINGER: return NSCursor.pointingHandCursor;
        case SIDEWAYS: return NSCursor.resizeLeftRightCursor;
        case UPDOWN: return NSCursor.resizeUpDownCursor;
        case CROSS: return NSCursor.crosshairCursor;
        case OPEN: return NSCursor.openHandCursor;
        case CLOSED: return NSCursor.closedHandCursor;
        case PLUS: return NSCursor.dragCopyCursor;
        case PENCIL: return pencil();
        case SCISSORS: return scissors();
        case ERASER: return eraser();
        default: return NSCursor.arrowCursor;
    }
}

@interface PzPointerView : NSView
@property (nonatomic) uint64_t kind;
@end
@implementation PzPointerView
- (NSView *)hitTest:(NSPoint)p { (void)p; return nil; }
- (BOOL)isAccessibilityElement { return NO; }
- (void)resetCursorRects {
    [super resetCursorRects];
    if (self.kind != ARROW) [self addCursorRect:self.bounds cursor:cursor_of(self.kind)];
}
@end

static PzPointerView *over(NSView *picture) {
    for (NSView *q in picture.subviews) if ([q isKindOfClass:PzPointerView.class]) return (PzPointerView *)q;
    return nil;
}

// The picture's class answers `cursorUpdate:` with our pointer while there is one, and else as before.
static void answer_for(Class picture) {
    static NSMutableSet *done;
    if (!done) done = [NSMutableSet set];
    if ([done containsObject:picture]) return;
    [done addObject:picture];
    SEL what = @selector(cursorUpdate:);
    Method m = class_getInstanceMethod(picture, what);
    if (!m) return;
    void (*before)(id, SEL, NSEvent *) = (void (*)(id, SEL, NSEvent *))method_getImplementation(m);
    class_replaceMethod(picture, what, imp_implementationWithBlock(^(NSView *v, NSEvent *e) {
        PzPointerView *p = over(v);
        if (p && p.kind != ARROW) [cursor_of(p.kind) set]; else before(v, what, e);
    }), method_getTypeEncoding(m));
}

// The mouse is over the window and nothing lies before it, or it pulls from it. Its outermost points are the system's own:
// there the window is made larger.
static BOOL within;
// With every picture. While the button is down it stays as it was: a pull that began at the window's edge is the system's.
static void look_where(NSWindow *w) {
    if ([NSEvent pressedMouseButtons] & 1u) return;
    NSRect all = [w.contentView convertRect:w.contentView.bounds toView:nil];
    within = NSPointInRect(w.mouseLocationOutsideOfEventStream, NSInsetRect(all, 5, 5));
}
static BOOL inside(NSWindow *w) {
    if (!NSApp.isActive) return NO;
    if ([NSEvent pressedMouseButtons] & 1u) return within;
    return within && [NSWindow windowNumberAtPoint:NSEvent.mouseLocation belowWindowWithWindowNumber:0] == w.windowNumber;
}

static const char *word_of(NSCursor *c) {
    static const char *words[] = { "arrow", "finger", "sideways", "updown", "cross", "open", "closed", "plus", "pencil", "scissors", "eraser" };
    for (uint64_t k = 0; k <= ERASER; k++) if (cursor_of(k) == c) return words[k];
    return "another";
}

// What the system really shows can only be asked for as a picture, and that may be set larger in the Mac's settings: both
// are drawn small, and compared by where they are drawn at all and how light they are there.
#define SMALL 20
static BOOL small(NSCursor *c, uint8_t *out) {
    CGImageRef image = [c.image CGImageForProposedRect:NULL context:nil hints:nil];
    if (!image) return NO;
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef g = CGBitmapContextCreate(out, SMALL, SMALL, 8, 4 * SMALL, space, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(space);
    if (!g) return NO;
    CGContextSetInterpolationQuality(g, kCGInterpolationHigh);
    CGContextDrawImage(g, CGRectMake(0, 0, SMALL, SMALL), image);
    CGContextRelease(g);
    return YES;
}

static BOOL alike(NSCursor *a, NSCursor *b) {
    if (a == b) return YES;
    uint8_t one[4 * SMALL * SMALL] = {0}, two[4 * SMALL * SMALL] = {0};
    if (!a || !b || !small(a, one) || !small(b, two)) return NO;
    long far = 0, all = 0;
    for (int i = 0; i < 4 * SMALL * SMALL; i++) { far += labs((long)one[i] - two[i]); all += one[i] > two[i] ? one[i] : two[i]; }
    return all > 0 && far * 5 < all;
}

// The small file beside the song. It is there only if something was wrong: a line each time the pointer was wrong for more
// than half a second, and one when it had to be put back again and again. Never more than 200 in one run.
static void note(const uint8_t *file, size_t n, NSString *line) {
    static int lines;
    if (!n || lines >= 200) return;
    lines++;
    NSString *path = [[NSString alloc] initWithBytes:file length:n encoding:NSUTF8StringEncoding];
    FILE *f = path ? fopen(path.fileSystemRepresentation, "a") : NULL;
    if (!f) return;
    NSDateFormatter *d = [NSDateFormatter new];
    d.dateFormat = @"yyyy-MM-dd HH:mm:ss";
    fprintf(f, "%s  %s\n", [d stringFromDate:NSDate.date].UTF8String, line.UTF8String);
    fclose(f);
}

// The wish and what was there before anything was put right, `here`; the screen itself is asked four times a second.
static void compare(NSWindow *w, uint64_t kind, NSCursor *here, const uint8_t *file, size_t n) {
    static NSTimeInterval looked, wrong_since;
    static uint64_t of = ERASER + 1, put_back;
    static BOOL told, tried;
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (of != kind) { of = kind; looked = now; wrong_since = 0; put_back = 0; told = tried = NO; return; }
    NSCursor *want = cursor_of(kind);
    NSPoint p = w.mouseLocationOutsideOfEventStream;
    int x = (int)p.x, y = (int)(w.contentView.frame.size.height - p.y);
    if (here != want && inside(w) && ++put_back == 10)
        note(file, n, [NSString stringWithFormat:@"AGAIN  %s had to be put back ten times, last from %s, at %d %d", word_of(want), word_of(here), x, y]);
    // What the arrow is on the screen is not asked for: over text the toolkit has a pointer of its own.
    if (kind == ARROW || now - looked < 0.25) return;
    looked = now;
    if (!inside(w)) { wrong_since = 0; return; }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    NSCursor *shown = NSCursor.currentSystemCursor;
#pragma clang diagnostic pop
    // Nothing to be had from the system is no mistake of the pointer.
    if (here == want && (!shown || alike(shown, want))) { wrong_since = 0; told = tried = NO; return; }
    // The program is right and the screen is not: it counts too, or a pointer taken off again and again would leave no line.
    if (here == want && !wrong_since && ++put_back == 10)
        note(file, n, [NSString stringWithFormat:@"AGAIN  %s was lost on the screen ten times, at %d %d", word_of(want), x, y]);
    if (!wrong_since) wrong_since = now;
    if (now - wrong_since > 0.5 && !told) {
        told = YES;
        note(file, n, [NSString stringWithFormat:@"WRONG  wanted %s, the program had %s, the screen shows %s, at %d %d", word_of(want), word_of(here),
            !shown ? "nothing known" : alike(shown, want) ? "the right one" : alike(shown, NSCursor.arrowCursor) ? "the arrow" : "another", x, y]);
    }
    // The program believes it is on, the screen does not show it: taken off and put on again, once and not in turns.
    if (tried) return;
    tried = YES;
    [NSCursor.arrowCursor set];
    [want set];
}

/// The window that is drawn into, to be named with every pointer; 0 while there is none.
uint64_t pz_window_number(void) {
    if (!NSThread.isMainThread) return 0;
    for (NSWindow *w in NSApp.windows)
        if (w.isVisible && w.contentView && !w.isSheet && ![w isKindOfClass:NSPanel.class] && [w standardWindowButton:NSWindowCloseButton]) return (uint64_t)w.windowNumber;
    return 0;
}

/// Called with every picture, for one window: 0 done, 1 not on the main thread, 2 no such window, 3 it has no picture.
uint64_t pz_window_pointer(uint64_t window, uint64_t kind, const uint8_t *file, size_t n) {
    if (!NSThread.isMainThread) return 1;
    if (kind > ERASER) kind = ARROW;
    @autoreleasepool {
        NSWindow *w = [NSApp windowWithWindowNumber:(NSInteger)window];
        if (!w || !w.isVisible || !w.contentView) return 2;
        look_where(w);
        // The picture: the first view that is drawn by Metal. What lies over or under it is not touched.
        NSView *picture = nil;
        for (NSView *q in w.contentView.subviews) if (!picture && [q.layer isKindOfClass:CAMetalLayer.class]) picture = q;
        if (!picture) return 3;
        PzPointerView *v = over(picture);
        if (!v) {
            if (kind == ARROW) return 0;
            answer_for(picture.class);
            v = [[PzPointerView alloc] initWithFrame:picture.bounds];
            v.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
            [picture addSubview:v];
        }
        NSCursor *want = cursor_of(kind), *here = NSCursor.currentCursor;
        if (v.kind != kind) {
            // Gone out of the window with one of ours still on: that one is taken off, and nothing else is touched.
            BOOL left = kind == ARROW && here == cursor_of(v.kind);
            v.kind = kind;
            [w invalidateCursorRectsForView:v];
            if (left || inside(w)) [want set];
            here = want;
        } else if (kind == ARROW && (here == want || !strcmp(word_of(here), "another"))) {
            // A pointer that is not one of ours belongs to the toolkit or to the system.
            here = want;
        } else if (here != want && inside(w)) {
            [want set];
        }
        compare(w, kind, here, file, n);
        return 0;
    }
}
