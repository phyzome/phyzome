// The bar at the top is the window's title bar and ours in one. An empty toolbar of the system makes it as high as it is,
// with the red, yellow and green button at half its height. A press in it reaches our picture; what is left to say is
// where the window may be moved by it: not over a control of ours, and everywhere else as in any window of the Mac.
//
// Where the Mac's own red, yellow and green buttons stand on the window: it draws up to its upper edge, so they
// lie on it. Asked of the system, because their size and place are its own.
#import <AppKit/AppKit.h>
#include <stdint.h>

static NSWindow *made(void) {
    static NSWindow *w;
    if (!w) {
        w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 1440, 900)
                                        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView
                                          backing:NSBackingStoreBuffered
                                            defer:YES];
        w.releasedWhenClosed = NO;
        w.titlebarAppearsTransparent = YES;
        w.toolbarStyle = NSWindowToolbarStyleUnified;
        w.toolbar = [[NSToolbar alloc] initWithIdentifier:@"phyzome.like"];
        [w setContentSize:NSMakeSize(1440, 900)];
    }
    return w;
}

NSWindow *pz_window_ours(void);  // window.m

// Left, top and size of each of the three, from the upper left corner, and the height of the title bar. Zeros where there are none, as in full screen.
// `shown` 0: of a window like ours that is never put on screen, for pictures without one.
void pz_window_buttons(uint64_t shown, float *out, size_t n) {
    for (size_t i = 0; i < n; i++) out[i] = 0.0f;
    if (n < 10 || !NSThread.isMainThread) return;
    @autoreleasepool {
        NSWindow *w = shown ? pz_window_ours() : made();
        if (!w || (w.styleMask & NSWindowStyleMaskFullScreen)) return;
        out[9] = (float)(w.contentView.frame.size.height - NSMaxY(w.contentLayoutRect));
        NSWindowButton kinds[3] = { NSWindowCloseButton, NSWindowMiniaturizeButton, NSWindowZoomButton };
        for (int i = 0; i < 3; i++) {
            NSButton *b = [w standardWindowButton:kinds[i]];
            if (!b || b.isHidden) continue;
            NSRect r = [b convertRect:b.bounds toView:nil];
            out[3 * i] = (float)r.origin.x;
            out[3 * i + 1] = (float)(w.contentView.frame.size.height - NSMaxY(r));
            out[3 * i + 2] = (float)r.size.width;
        }
    }
}

#define PLACES 48
static float places[4 * PLACES];
static size_t places_n;
static NSTimeInterval turned;

// Whether nothing of ours lies there.
static BOOL free_at(NSWindow *w, NSPoint p) {
    float x = (float)p.x, y = (float)(w.contentView.frame.size.height - p.y);
    for (size_t i = 0; i < places_n; i++) {
        const float *r = places + 4 * i;
        if (x >= r[0] && x < r[0] + r[2] && y >= r[1] && y < r[1] + r[3]) return NO;
    }
    return YES;
}

// Whether a press there is one on the empty bar: not on a control of ours, nor on the Mac's three buttons.
BOOL pz_window_bar_is_free(NSWindow *w, NSPoint p) {
    if (p.y < NSMaxY(w.contentLayoutRect) || p.y > w.contentView.frame.size.height || !free_at(w, p)) return NO;
    for (NSWindowButton k = NSWindowCloseButton; k <= NSWindowZoomButton; k++) {
        NSButton *b = [w standardWindowButton:k];
        if (b && !b.isHidden && NSPointInRect(p, [b convertRect:b.bounds toView:nil])) return NO;
    }
    return YES;
}

// Over a control the window does not move; the system asks this before the press is ours, so it is set as the pointer comes.
static void may_move(NSWindow *w) {
    if (!w || ([NSEvent pressedMouseButtons] & 1u)) return;
    BOOL free = free_at(w, w.mouseLocationOutsideOfEventStream);
    if (w.isMovable != free) w.movable = free;
}

// The controls in the bar, each left, top, width and height; called with every picture.
void pz_window_places(const float *at, size_t n) {
    if (!NSThread.isMainThread) return;
    @autoreleasepool {
        places_n = n / 4 < PLACES ? n / 4 : PLACES;
        for (size_t i = 0; i < 4 * places_n; i++) places[i] = at[i];
        NSWindow *w = pz_window_ours();
        static BOOL begun;
        if (w && !begun) {
            begun = YES;
            [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskMouseMoved | NSEventMaskLeftMouseUp handler:^NSEvent *(NSEvent *e) { may_move(pz_window_ours()); return e; }];
            // In full screen the system would lay its toolbar over ours. Another song opens a new window: it is looked up each time.
            NSNotificationCenter *c = NSNotificationCenter.defaultCenter;
            [c addObserverForName:NSWindowWillEnterFullScreenNotification object:nil queue:nil usingBlock:^(NSNotification *m) { if (m.object != pz_window_ours()) return; turned = NSProcessInfo.processInfo.systemUptime; ((NSWindow *)m.object).toolbar.visible = NO; }];
            [c addObserverForName:NSWindowWillExitFullScreenNotification object:nil queue:nil usingBlock:^(NSNotification *m) { if (m.object != pz_window_ours()) return; turned = NSProcessInfo.processInfo.systemUptime; ((NSWindow *)m.object).toolbar.visible = YES; }];
        }
        // The change can fail: once it is over, what the window is decides.
        BOOL wants = !(w.styleMask & NSWindowStyleMaskFullScreen);
        if (w && w.toolbar && w.toolbar.isVisible != wants && NSProcessInfo.processInfo.systemUptime - turned > 3.0) w.toolbar.visible = wants;
        may_move(w);
    }
}

// The Mac's Reduce Motion. Asked once, and again when the system says that such a setting has changed.
uint64_t pz_window_still(void) {
    static BOOL still;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSWorkspace *mac = NSWorkspace.sharedWorkspace;
        still = mac.accessibilityDisplayShouldReduceMotion;
        [mac.notificationCenter addObserverForName:NSWorkspaceAccessibilityDisplayOptionsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) {
            (void)n;
            still = NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
        }];
    });
    return still ? 1u : 0u;
}
