// The window as a document of the Mac: it carries the name of its song and knows the file behind it, stands where it stood
// at the last start, and hears a double click on the bar at the top as the Mac is set to.
#import <AppKit/AppKit.h>
#include <stdint.h>

// Studio's window. A panel, a sheet and a window that was put away are not meant.
NSWindow *pz_window_ours(void) {
    for (NSWindow *q in NSApp.windows) if ([q standardWindowButton:NSWindowCloseButton] && !q.isSheet && ![q isKindOfClass:NSPanel.class] && q.contentView && (q.isVisible || q.isMiniaturized)) return q;
    return nil;
}

// The window with the song.
static __weak NSWindow *ours;

// ---- its name

// The title is not drawn, the bar has the logo there; the Window menu, the Dock, Mission Control and VoiceOver say it.
void pz_window_named(NSWindow *w, NSString *name, NSString *path) {
    if (name.length) w.title = name;
    w.representedURL = path.length ? [NSURL fileURLWithPath:path] : nil;
}

// ---- its place

// Where a window of this frame is to stand: as it was, if a hand can reach its bar there; else moved and made smaller until it lies
// on the first of these screens, `least` the smallest it can be. A screen is what is free of the Dock and the menus on it.
NSRect pz_window_reachable(NSRect f, NSArray<NSValue *> *screens, NSSize least) {
    if (!screens.count) return f;
    for (NSValue *v in screens) {
        NSRect bar = NSMakeRect(NSMinX(f), NSMaxY(f) - 40, f.size.width, 40), on = NSIntersectionRect(bar, v.rectValue);
        if (on.size.width >= MIN(200, f.size.width) && on.size.height >= 30) return f;
    }
    NSRect s = screens[0].rectValue;
    f.size.width = MAX(least.width, MIN(f.size.width, s.size.width));
    f.size.height = MAX(least.height, MIN(f.size.height, s.size.height));
    f.origin.x = MAX(NSMinX(s), MIN(NSMinX(f), NSMaxX(s) - f.size.width));
    // The bar at the top comes first, also where the window is higher than the screen.
    f.origin.y = MIN(MAX(NSMinY(f), NSMinY(s)), NSMaxY(s) - f.size.height);
    return f;
}

static BOOL ordinary(NSWindow *w) { return w && !(w.styleMask & NSWindowStyleMaskFullScreen) && !w.isMiniaturized; }

// Puts the window where the last one stood that was kept under this name, and keeps its place from now on. NO: none was kept.
BOOL pz_window_keeps(NSWindow *w, NSString *name) {
    BOOL was = [w setFrameUsingName:name force:YES];
    if (was) {
        NSMutableArray *screens = [NSMutableArray new];
        for (NSScreen *s in NSScreen.screens) [screens addObject:[NSValue valueWithRect:s.visibleFrame]];
        NSRect f = pz_window_reachable(w.frame, screens, w.minSize);
        if (!NSEqualRects(f, w.frame)) [w setFrame:f display:NO];
    }
    // In full screen it is the size of the screen: that is not the place meant.
    __weak NSWindow *it = w;
    void (^keep)(NSNotification *) = ^(NSNotification *n) { (void)n; NSWindow *q = it; if (ordinary(q) && !q.inLiveResize) [q saveFrameUsingName:name]; };
    static NSMutableArray *ears;
    NSNotificationCenter *c = NSNotificationCenter.defaultCenter;
    for (id e in ears) [c removeObserver:e];
    ears = [NSMutableArray new];
    for (NSNotificationName n in @[ NSWindowDidMoveNotification, NSWindowDidResizeNotification, NSWindowDidEndLiveResizeNotification ]) [ears addObject:[c addObserverForName:n object:w queue:nil usingBlock:keep]];
    return was;
}

// ---- a double click on its bar

// What the Mac is set to under "Double-click a window's title bar to": zoom where nothing is said.
void pz_window_double_click(NSWindow *w, NSString *does) {
    static NSRect before;
    if (!w || (w.styleMask & NSWindowStyleMaskFullScreen)) return;
    if ([does isEqualToString:@"None"]) return;
    if ([does isEqualToString:@"Minimize"]) { [w performMiniaturize:nil]; return; }
    if ([does isEqualToString:@"Fill"] && w.screen) {
        NSRect all = w.screen.visibleFrame;
        BOOL full = NSEqualRects(w.frame, all);
        if (full && before.size.width <= 0) return;
        NSRect to = full ? before : all;
        if (!full) before = w.frame;
        [w setFrame:to display:YES animate:!NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion];
        return;
    }
    [w performZoom:nil];
}

// What is folded in the panel of the track, and whether a hand opened or closed it, kept by the Mac for this app alone.
void pz_settings_chosen(void);  // settings.m
static NSString *const FOLDED = @"folded in the track panel";
void pz_window_folded_keep(uint64_t bits) { if (NSBundle.mainBundle.bundleIdentifier) { [NSUserDefaults.standardUserDefaults setInteger:(NSInteger)(bits & 31u) forKey:FOLDED]; pz_settings_chosen(); } }
uint64_t pz_window_folded_kept(void) { return NSBundle.mainBundle.bundleIdentifier ? (uint64_t)[NSUserDefaults.standardUserDefaults integerForKey:FOLDED] & 31u : 0; }

static NSString *set_to(void) { return [NSUserDefaults.standardUserDefaults stringForKey:@"AppleActionOnDoubleClick"] ?: @"Maximize"; }

// Done when the button is up again and the window still stands where it stood: a hand that pulls it has meant that, and where
// the Mac itself has heard the double click it is not done twice.
static void when_let_go(NSWindow *w, NSRect was) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        if (!w.isVisible || w.isMiniaturized || !NSEqualRects(w.frame, was)) return;
        if ([NSEvent pressedMouseButtons] & 1u) { when_let_go(w, was); return; }
        pz_window_double_click(w, set_to());
    });
}

BOOL pz_window_bar_is_free(NSWindow *w, NSPoint p);  // buttons.m

static void hear_double_clicks(void) {
    static BOOL begun;
    if (begun) return;
    begun = YES;
    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDown handler:^NSEvent *(NSEvent *e) {
        NSWindow *w = pz_window_ours();
        if (e.window == w && w && e.clickCount == 2 && !w.attachedSheet && pz_window_bar_is_free(w, e.locationInWindow)) when_let_go(w, w.frame);
        return e;
    }];
}

// This song is in the window now: its name and its file, a line each.
void pz_window_song(const uint8_t *at, size_t n) {
    if (!NSThread.isMainThread) return;
    @autoreleasepool {
        NSWindow *w = pz_window_ours();
        NSString *said = [[NSString alloc] initWithBytes:at length:n encoding:NSUTF8StringEncoding] ?: @"";
        NSRange cut = [said rangeOfString:@"\n"];
        if (!w || cut.location == NSNotFound) return;
        ours = w;
        pz_window_named(w, [said substringToIndex:cut.location], [said substringFromIndex:NSMaxRange(cut)]);
        // As with Open Recent: for the app, not for a program that is only being tried.
        if (NSBundle.mainBundle.bundleIdentifier) pz_window_keeps(w, @"Studio");
        hear_double_clicks();
    }
}

// ---- whether it can be seen

// 0: Studio is hidden or its window is in the Dock. A window that only lies under others counts as seen: whatever has to be read brings it to the front.
BOOL pz_window_is_seen(NSWindow *w, BOOL hidden) { return !w || (!hidden && w.isVisible && !w.isMiniaturized); }
uint64_t pz_window_seen(void) { return !NSThread.isMainThread || pz_window_is_seen(ours, NSApp.isHidden); }

void pz_window_front(void) {
    NSWindow *w = ours;
    if (!NSThread.isMainThread || !w) return;
    @autoreleasepool {
        if (NSApp.isHidden) [NSApp unhide:nil];
        if (w.isMiniaturized) [w deminiaturize:nil];
        [w makeKeyAndOrderFront:nil];
        [NSApp activateIgnoringOtherApps:YES];
    }
}

// ---- light and dark

static BOOL mac_is_dark(void) { return [[NSUserDefaults.standardUserDefaults stringForKey:@"AppleInterfaceStyle"] isEqualToString:@"Dark"]; }

// What was chosen in the window: 0 as the Mac, 1 light, 2 dark. It is kept under this name, or nowhere without one.
NSInteger pz_window_look_kept(NSString *name) { NSInteger n = name ? [NSUserDefaults.standardUserDefaults integerForKey:name] : 0; return n == 1 || n == 2 ? n : 0; }
void pz_window_look_keep(NSString *name, NSInteger look) {
    if (name && look != pz_window_look_kept(name)) { [NSUserDefaults.standardUserDefaults setInteger:look forKey:name]; pz_settings_chosen(); }
    // The menus and the panels are the Mac's own: they go along.
    NSApp.appearance = look ? [NSAppearance appearanceNamed:look == 2 ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua] : nil;
}

// `chosen`: 0 only asks, else what is chosen now and one more. Gives back 1 where the Mac is dark, and what was kept times two.
uint64_t pz_window_look(uint64_t chosen) {
    if (!NSThread.isMainThread) return 0;
    @autoreleasepool {
        static BOOL dark;
        static uint64_t was;
        static dispatch_once_t once;
        dispatch_once(&once, ^{
            dark = mac_is_dark();
            [NSDistributedNotificationCenter.defaultCenter addObserverForName:@"AppleInterfaceThemeChangedNotification" object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) { (void)n; dark = mac_is_dark(); }];
        });
        // For the app, not for a program that is only being tried.
        NSString *name = NSBundle.mainBundle.bundleIdentifier ? @"Appearance" : nil;
        if (chosen && chosen != was && NSApp) { was = chosen; pz_window_look_keep(name, (NSInteger)chosen - 1); }
        return (dark ? 1u : 0u) | (uint64_t)pz_window_look_kept(name) << 1;
    }
}
