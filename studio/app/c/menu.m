// The Mac's menus. Studio hands over a table; a pick, a chosen file or a typed name waits here until Studio's loop takes it.
// The toolkit makes a bar of its own at the start. Its Edit menu is the one it never sends keys to, so ours is written into that
// very menu: Undo by key stays with the window and happens once. Of the others the keys with Cmd come from the bar alone.
#import <AppKit/AppKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/runtime.h>
#include <sys/sysctl.h>
#include <stdint.h>

enum { OPEN = 1, CREATE = 2, COPY = 3, NAME = 4, OPEN_THIS = 5, AUDIO = 6, REPORT = 7, SIDE = 8, AUDIO_SOLO = 9, NOTHING_YET = 10, AUDIO_SHORT = 18, AUDIO_SOLO_SHORT = 19, SHARE = 33, PLACE = 35, RENAME = 36, BRING = 96, BROUGHT = 97, DROPPED = 98, AUDIO_LOOP = 99, AUDIO_LOOP_RINGS = 100 };  // as in app/src/mac_menu.blood
#define RECENTS 900
#define BESIDE 1000000  // an item of the menu of a right click has this on top of its number
enum { UNDO = 20, REDO = 21, ALL = 22, CUT_IT = 25, COPY_IT = 26, PASTE_IT = 27 };  // as in app_ui/src/menu_table.blood

static NSMutableArray<NSArray *> *waiting;                 // each a number and a text
static NSMutableDictionary<NSNumber *, NSArray *> *table;  // title, usable, ticked
static BOOL open_now;                                      // a menu is open; `shut`: when the last one closed
static NSTimeInterval shut;
static NSWindow *asking;                                   // the Mac's own panel that is open

static void say(uint64_t id, NSString *text) {
    if (!waiting) waiting = [NSMutableArray new];
    // Files are never dropped: how many come in at once is for Studio to say.
    if (waiting.count < 64 || id == BROUGHT || id == DROPPED) [waiting addObject:@[ @(id), text ?: @"" ]];
}

static NSString *text_of(const uint8_t *at, size_t n) { return [[NSString alloc] initWithBytes:at length:n encoding:NSUTF8StringEncoding] ?: @""; }

NSWindow *pz_window_ours(void);  // window.m
NSMenuItem *pz_settings_item(void);  // settings.m
BOOL pz_settings_front(void);
void pz_settings_rows(NSArray<NSArray<NSString *> *> *rows);
void pz_menu_say(uint64_t id, NSString *text) { say(id, text); }

// "Sound/Bass" is Bass in the menu Sound. Only these have a menu of their own: an effect may have a / in its name.
static NSString *head_of(NSString *title) {
    NSRange cut = [title rangeOfString:@"/"];
    if (cut.location == NSNotFound) return nil;
    NSString *head = [title substringToIndex:cut.location];
    return [@[ @"Sound", @"New Track with Sound", @"Tool", @"Snap", @"New Notes", @"Bars", @"Pitches", @"Monitor", @"Loudness", @"Add Effect", @"Microphone", @"Headphones", @"Go to Track", @"Appearance", @"Versions", @"Count In", @"Settings Input", @"Settings Headphones" ] containsObject:head] ? head : nil;
}
static NSString *own_of(NSString *title) { NSString *head = head_of(title); return head ? [title substringFromIndex:head.length + 1] : title; }

// What is there already is never written into.
@interface PzPlace : NSObject <NSOpenSavePanelDelegate>
@property(strong) NSURL *own;  // the folder of the song that gets a name: it may keep the one it has
@end
@implementation PzPlace
- (BOOL)panel:(id)sender validateURL:(NSURL *)url error:(NSError **)why {
    (void)sender;
    id a = nil, b = nil;
    if (self.own && [self.own getResourceValue:&a forKey:NSURLFileResourceIdentifierKey error:nil] && [url getResourceValue:&b forKey:NSURLFileResourceIdentifierKey error:nil] && [a isEqual:b]) return YES;
    if (![url checkResourceIsReachableAndReturnError:nil]) return YES;
    if (why) *why = [NSError errorWithDomain:@"PHYZOME" code:1 userInfo:@{ NSLocalizedDescriptionKey : @"There is already something with this name.", NSLocalizedRecoverySuggestionErrorKey : @"Choose another name. Nothing was changed." }];
    return NO;
}
@end

static SEL field_does(NSInteger tag) {
    switch (tag) {
        case UNDO: return @selector(undo:);
        case REDO: return @selector(redo:);
        case ALL: return @selector(selectAll:);
        case CUT_IT: return @selector(cut:);
        case COPY_IT: return @selector(copy:);
        case PASTE_IT: return @selector(paste:);
        default: return nil;
    }
}

// The effects, the devices and the tracks are others each time: their names say what was meant. As `menu_changes` in app_ui/src/menu_choices.blood.
static BOOL changes(NSInteger tag) { return tag >= 300 && tag != RECENTS; }

// The name of a group between the items.
static void group(NSMenu *m, NSString *name) {
    if (@available(macOS 14.0, *)) { [m addItem:[NSMenuItem sectionHeaderWithTitle:name]]; return; }
    [m addItemWithTitle:name action:nil keyEquivalent:@""].enabled = NO;
}

@interface PzMenu : NSObject <NSMenuItemValidation, NSMenuDelegate>
@end
NSDictionary<NSAboutPanelOptionKey, id> *pz_menu_about(void);
@implementation PzMenu
// Keys without Cmd are the window's own and only shown here: an item is not to act a second time for one of them.
- (void)pick:(NSMenuItem *)it {
    NSEvent *e = NSApp.currentEvent;
    BOOL bare = e.type == NSEventTypeKeyDown && !(it.keyEquivalentModifierMask & NSEventModifierFlagCommand);
    if (bare && it.keyEquivalent.length && !open_now && NSProcessInfo.processInfo.systemUptime - shut > 0.5) return;
    // In the name field of a panel these are the field's.
    if (asking) { SEL own = field_does(it.tag); if (own) [NSApp sendAction:own to:nil from:it]; return; }
    say((uint64_t)it.tag, changes(it.tag) ? it.title : @"");
}
- (void)beside:(NSMenuItem *)it { say(BESIDE + (uint64_t)it.tag, @""); }
- (void)recent:(NSMenuItem *)it { say(OPEN_THIS, ((NSURL *)it.representedObject).path); }
- (void)forget:(NSMenuItem *)it { (void)it; [NSDocumentController.sharedDocumentController clearRecentDocuments:nil]; }
- (void)about:(NSMenuItem *)it { (void)it; [NSApp orderFrontStandardAboutPanelWithOptions:pz_menu_about()]; }
- (void)page:(NSMenuItem *)it { [NSWorkspace.sharedWorkspace openURL:it.representedObject]; }
- (BOOL)validateMenuItem:(NSMenuItem *)it {
    if (it.action == @selector(page:)) return YES;
    // With Settings in front no key is meant for the song.
    if (pz_settings_front() && !open_now) return NO;
    if (asking) return it.action == @selector(pick:) && field_does(it.tag) != nil;
    if (it.action == @selector(recent:)) return [table[@RECENTS][1] boolValue];
    if (it.action != @selector(pick:) && it.action != @selector(beside:)) return YES;
    NSArray *has = table[@(it.tag)];
    if (!has) return NO;
    it.title = has[0];
    it.state = [has[2] boolValue] ? NSControlStateValueOn : NSControlStateValueOff;
    // Why it is grey, below its name.
    if (@available(macOS 14.4, *)) it.subtitle = [has[4] length] ? has[4] : nil;
    return [has[1] boolValue];
}
- (void)menuNeedsUpdate:(NSMenu *)m {
    [m removeAllItems];
    NSMutableSet *seen = [NSMutableSet new];
    for (NSURL *u in NSDocumentController.sharedDocumentController.recentDocumentURLs) {
        // A song that was renamed stands here under its new name only.
        if ([seen containsObject:u.path] || ![u checkResourceIsReachableAndReturnError:nil]) continue;
        [seen addObject:u.path];
        // Many songs are called song.json: then the folder says which.
        NSString *name = u.lastPathComponent;
        if ([name isEqualToString:@"song.json"]) name = u.URLByDeletingLastPathComponent.lastPathComponent;
        NSMenuItem *it = [m addItemWithTitle:name action:@selector(recent:) keyEquivalent:@""];
        it.target = self;
        it.representedObject = u;
        it.toolTip = u.path;
    }
    if (m.numberOfItems) [m addItem:NSMenuItem.separatorItem];
    [m addItemWithTitle:@"Clear Menu" action:@selector(forget:) keyEquivalent:@""].target = self;
}
@end

static PzMenu *hand;

static NSMenu *under(NSMenu *bar, NSString *title) {
    for (NSMenuItem *q in bar.itemArray) if ([q.submenu.title isEqualToString:title]) return q.submenu;
    return nil;
}

static NSMenu *added(NSMenu *bar, NSString *title, NSInteger at) {
    NSMenuItem *top = [NSMenuItem new];
    top.submenu = [[NSMenu alloc] initWithTitle:title];
    [bar insertItem:top atIndex:MIN(at, bar.numberOfItems)];
    return top.submenu;
}

// The manual's pages, as make-app.sh has put them into the app. What the table has for Help comes under them.
static void help(NSMenu *bar) {
    NSURL *in = [NSBundle.mainBundle.resourceURL URLByAppendingPathComponent:@"manual"];
    NSString *list = [NSString stringWithContentsOfURL:[in URLByAppendingPathComponent:@"pages.txt"] encoding:NSUTF8StringEncoding error:nil];
    NSMenu *m = added(bar, @"Help", bar.numberOfItems);
    for (NSString *line in [list componentsSeparatedByString:@"\n"]) {
        NSArray<NSString *> *f = [line componentsSeparatedByString:@"\t"];
        if (f.count != 2) continue;
        NSMenuItem *it = [m addItemWithTitle:f[1] action:@selector(page:) keyEquivalent:@""];
        it.target = hand;
        it.representedObject = [in URLByAppendingPathComponent:f[0]];
    }
    if (m.numberOfItems) [m addItem:NSMenuItem.separatorItem];
    NSApp.helpMenu = m;
}

static void hear_right_clicks(void);

static BOOL is_filled(NSString *head) { return head && [@[ @"Add Effect", @"Microphone", @"Headphones", @"Go to Track", @"Sound", @"New Track with Sound", @"Versions" ] containsObject:head]; }

// Writes these menus anew, each when what stands in it has changed.
static void refill(NSArray<NSArray<NSString *> *> *rows) {
    static NSMutableDictionary<NSString *, NSString *> *stood;
    if (!stood) stood = [NSMutableDictionary new];
    NSMutableDictionary<NSString *, NSMutableArray *> *all = [NSMutableDictionary new];
    for (NSArray<NSString *> *f in rows) {
        NSString *head = head_of(f[2]);
        if (!is_filled(head)) continue;
        if (!all[head]) all[head] = [NSMutableArray new];
        [all[head] addObject:f];
    }
    for (NSString *head in all) {
        NSMutableString *now = [NSMutableString new];
        for (NSArray<NSString *> *f in all[head]) [now appendFormat:@"%@\t%@\n", f[1], f[2]];
        if ([now isEqualToString:stood[head]]) continue;
        stood[head] = now;
        NSMenu *m = [under(NSApp.mainMenu, ((NSArray<NSString *> *)[all[head] firstObject])[0]) itemWithTitle:head].submenu;
        [m removeAllItems];
        for (NSArray<NSString *> *f in all[head]) {
            NSString *own = own_of(f[2]);
            if (f[1].integerValue) { NSMenuItem *it = [m addItemWithTitle:own action:@selector(pick:) keyEquivalent:@""]; it.target = hand; it.tag = f[1].integerValue; it.keyEquivalentModifierMask = 0; }
            else if ([own hasPrefix:@"="]) group(m, [own substringFromIndex:1]);
            else [m addItem:NSMenuItem.separatorItem];
        }
    }
}

static NSString *named = @""; // how the program is called, from the window (package brand)
static NSString *beta = @"";  // what it says of itself while it is a beta, from the window (beta.blood); empty: it is none

// What About shows beside the name and the icon, which the Mac takes from the app.
NSDictionary<NSAboutPanelOptionKey, id> *pz_menu_about(void) {
    if (!beta.length) return @{};
    NSString *version = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"";
    NSMutableParagraphStyle *middle = [NSMutableParagraphStyle new];
    middle.alignment = NSTextAlignmentCenter;
    NSDictionary *look = @{ NSFontAttributeName : [NSFont systemFontOfSize:NSFont.smallSystemFontSize], NSForegroundColorAttributeName : NSColor.labelColor, NSParagraphStyleAttributeName : middle };
    return @{ NSAboutPanelOptionApplicationVersion : [version stringByAppendingString:version.length ? @" Beta" : @"Beta"], NSAboutPanelOptionCredits : [[NSAttributedString alloc] initWithString:beta attributes:look] };
}
static void make(NSArray<NSArray<NSString *> *> *rows) {
    NSMenu *bar = NSApp.mainMenu;
    hand = [PzMenu new];
    NSMenu *app = bar.itemArray.firstObject.submenu;
    [app insertItemWithTitle:[@"About " stringByAppendingString:named] action:@selector(about:) keyEquivalent:@"" atIndex:0].target = hand;
    [app insertItem:NSMenuItem.separatorItem atIndex:1];
    [app insertItem:pz_settings_item() atIndex:2];
    [app insertItem:NSMenuItem.separatorItem atIndex:3];
    NSMenuItem *services = [app insertItemWithTitle:@"Services" action:nil keyEquivalent:@"" atIndex:4];
    services.submenu = [[NSMenu alloc] initWithTitle:@"Services"];
    NSApp.servicesMenu = services.submenu;
    [app insertItem:NSMenuItem.separatorItem atIndex:5];

    NSMenu *file = added(bar, @"File", 1), *edit = under(bar, @"Edit"), *view = under(bar, @"View"), *window = under(bar, @"Window");
    added(bar, @"Track", 3);
    added(bar, @"Song", 4);
    added(bar, @"Play", 5);
    help(bar);
    [edit removeAllItems];
    NSInteger in_view = 0;
    for (NSArray<NSString *> *f in rows) {
        NSMenu *m = under(bar, f[0]);
        if (!m) continue;
        // Above what the toolkit has in View.
        NSInteger at = m == view ? in_view : m.numberOfItems, id = f[1].integerValue;
        // One of a menu that is another each time: only the menu stands here, `refill` writes it.
        if (is_filled(head_of(f[2]))) {
            NSString *head = head_of(f[2]);
            if ([m itemWithTitle:head]) continue;
            NSMenuItem *it = [m insertItemWithTitle:head action:nil keyEquivalent:@"" atIndex:at];
            it.submenu = [[NSMenu alloc] initWithTitle:head];
            if (m == view) in_view++;
            continue;
        }
        // A line between the items of "Sound/".
        if (id == 0 && [f[2] hasSuffix:@"/"]) { [[m itemWithTitle:[f[2] substringToIndex:f[2].length - 1]].submenu addItem:NSMenuItem.separatorItem]; continue; }
        // "Sound/Bass": Bass in a menu of its own.
        NSString *head = head_of(f[2]), *whole = head ?: f[2];
        NSMenuItem *of = head ? [m itemWithTitle:whole] : nil;
        if (!of && m == view) in_view++;
        if (id == 0) { [m insertItem:NSMenuItem.separatorItem atIndex:at]; continue; }
        if (id == RECENTS) {
            NSMenuItem *it = [m insertItemWithTitle:f[2] action:nil keyEquivalent:@"" atIndex:at];
            it.submenu = [[NSMenu alloc] initWithTitle:f[2]];
            it.submenu.delegate = hand;
            continue;
        }
        if (head) {
            if (!of) {
                of = [m insertItemWithTitle:whole action:nil keyEquivalent:@"" atIndex:at];
                of.submenu = [[NSMenu alloc] initWithTitle:whole];
            }
            m = of.submenu;
            at = m.numberOfItems;
        }
        // With Shift the Mac finds the key by its capital letter alone; one that has none needs the sign.
        BOOL big = [f[4] containsString:@"s"];
        NSString *key = big ? f[3].uppercaseString : f[3];
        NSMenuItem *it = [m insertItemWithTitle:table[@(id)][0] action:@selector(pick:) keyEquivalent:key atIndex:at];
        it.target = hand;
        it.tag = id;
        NSEventModifierFlags mods = 0;
        if ([f[4] containsString:@"c"]) mods |= NSEventModifierFlagCommand;
        if ([f[4] containsString:@"o"]) mods |= NSEventModifierFlagOption;
        if (big && [key isEqualToString:f[3]]) mods |= NSEventModifierFlagShift;
        it.keyEquivalentModifierMask = mods;
    }
    if (in_view) [view insertItem:NSMenuItem.separatorItem atIndex:in_view];
    // Close belongs to File, above Save. It is the toolkit's own item, which it goes on looking after.
    if ([window indexOfItemWithTarget:nil andAction:@selector(arrangeInFront:)] < 0) {
        [window addItem:NSMenuItem.separatorItem];
        [window addItemWithTitle:@"Bring All to Front" action:@selector(arrangeInFront:) keyEquivalent:@""];
    }
    for (NSMenuItem *q in window.itemArray.copy) if (q.action == @selector(performClose:)) {
        [window removeItem:q];
        NSInteger at = [file indexOfItemWithTarget:hand andAction:@selector(pick:)];
        for (NSInteger i = 0; i < file.numberOfItems; i++) if ([file itemAtIndex:i].isSeparatorItem) { at = i + 1; break; }
        [file insertItem:q atIndex:MAX(at, 0)];
    }
    hear_right_clicks();
    NSNotificationCenter *c = NSNotificationCenter.defaultCenter;
    [c addObserverForName:NSMenuDidBeginTrackingNotification object:nil queue:nil usingBlock:^(NSNotification *m) { (void)m; open_now = YES; }];
    [c addObserverForName:NSMenuDidEndTrackingNotification object:nil queue:nil usingBlock:^(NSNotification *m) { (void)m; open_now = NO; shut = NSProcessInfo.processInfo.systemUptime; }];
}

// The whole table, a line for each item: menu, number, title, key, "c" with Cmd, "s" with Shift and "o" with Option, "1" usable, "1" ticked. Called when it has changed.
void pz_menu_set(const uint8_t *at, size_t n) {
    if (!NSThread.isMainThread || !NSApp.mainMenu) return;
    @autoreleasepool {
        NSMutableArray *rows = [NSMutableArray new], *all = [NSMutableArray new];
        table = [NSMutableDictionary new];
        for (NSString *line in [text_of(at, n) componentsSeparatedByString:@"\n"]) {
            NSArray<NSString *> *f = [line componentsSeparatedByString:@"\t"];
            if (f.count == 2) { named = f[0]; beta = f[1]; } // the first line
            if (f.count != 7 && f.count != 8) continue;
            [all addObject:f];
            // What is in the menu "-" comes under a right click only.
            if (![f[0] isEqualToString:@"-"]) [rows addObject:f];
            // "Snap/1/16" stands in Snap as 1/16.
            table[@(f[1].integerValue)] = @[ own_of(f[2]), @([f[5] isEqualToString:@"1"]), @([f[6] isEqualToString:@"1"]), head_of(f[2]) ?: @"", f.count == 8 ? f[7] : @"" ];
        }
        if (!hand) make(rows);
        refill(rows);
        pz_settings_rows(all);
    }
}

// ---- the menu of a right click

static NSEvent *beside;  // the click it stands at

// Return held down is one Return: it opens or closes the sound once.
BOOL pz_menu_return_again(NSEvent *e) { return e.type == NSEventTypeKeyDown && e.isARepeat && (e.keyCode == 36 || e.keyCode == 76); }

// The click is told with its place; what lies there Studio picks, and calls for the menu once that is seen.
static void hear_right_clicks(void) {
    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent *(NSEvent *e) { return pz_menu_return_again(e) && e.window == pz_window_ours() && !e.window.attachedSheet ? nil : e; }];
    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskRightMouseDown | NSEventMaskLeftMouseDown handler:^NSEvent *(NSEvent *e) {
        if (e.type == NSEventTypeLeftMouseDown && !(e.modifierFlags & NSEventModifierFlagControl)) return e;
        NSWindow *w = pz_window_ours();
        if (!w || e.window != w || w.attachedSheet || asking) return e;
        NSPoint p = e.locationInWindow;
        if (!NSPointInRect(p, w.contentLayoutRect)) return e;
        beside = e;
        say(SIDE, [NSString stringWithFormat:@"%.2f %.2f", p.x, w.contentView.frame.size.height - p.y]);
        return e;
    }];
}

// Items of the table by their numbers, "-" a line between two, "=Name" the name of a group; "^" before a number: without the menu it has in the bar. No keys are shown: the Mac has them in the bar only.
NSMenu *pz_menu_side_of(NSString *ids) {
    NSMenu *m = [[NSMenu alloc] initWithTitle:@""];
    for (NSString *id in [ids componentsSeparatedByString:@"\n"]) {
        if (!id.length) continue;
        if ([id isEqualToString:@"-"]) { [m addItem:NSMenuItem.separatorItem]; continue; }
        if ([id hasPrefix:@"at "]) continue;
        if ([id hasPrefix:@"="]) { group(m, [id substringFromIndex:1]); continue; }
        NSRange cut = [id rangeOfString:@"/="];
        if (cut.location != NSNotFound) {
            NSString *head = [id substringToIndex:cut.location];
            NSMenuItem *of = [m itemWithTitle:head] ?: [m addItemWithTitle:head action:nil keyEquivalent:@""];
            if (!of.submenu) of.submenu = [[NSMenu alloc] initWithTitle:head];
            group(of.submenu, [id substringFromIndex:NSMaxRange(cut)]);
            continue;
        }
        // "Sound/": a line in the menu Sound.
        if ([id hasSuffix:@"/"]) { [[m itemWithTitle:[id substringToIndex:id.length - 1]].submenu addItem:NSMenuItem.separatorItem]; continue; }
        BOOL flat = [id hasPrefix:@"^"];
        NSInteger tag = [flat ? [id substringFromIndex:1] : id integerValue];
        NSArray *has = table[@(tag)];
        if (!has) continue;
        NSMenu *in = m;
        if ([has[3] length] && !flat) {
            NSMenuItem *of = [m itemWithTitle:has[3]] ?: [m addItemWithTitle:has[3] action:nil keyEquivalent:@""];
            if (!of.submenu) of.submenu = [[NSMenu alloc] initWithTitle:has[3]];
            in = of.submenu;
        }
        NSMenuItem *it = [in addItemWithTitle:has[0] action:@selector(beside:) keyEquivalent:@""];
        it.target = hand;
        it.tag = tag;
        if ([has[2] boolValue]) it.state = NSControlStateValueOn;
    }
    return m;
}

// Opens it where the click was, or with "at X TOP FOOT" in the first line at the button that stands there, and holds until it is closed. One with a
// tick lies with that item over the button, as the Mac's own do.
void pz_menu_side(const uint8_t *at, size_t n) {
    NSEvent *e = beside;
    beside = nil;
    if (!NSThread.isMainThread || asking) return;
    @autoreleasepool {
        NSString *ids = text_of(at, n);
        NSMenu *m = pz_menu_side_of(ids);
        NSView *on = pz_window_ours().contentView;
        int x, top, foot;
        if (sscanf(ids.UTF8String, "at %d %d %d", &x, &top, &foot) == 3) {
            if (!m.numberOfItems || !on) return;
            NSMenuItem *is = nil;
            for (NSMenuItem *it in m.itemArray) if (it.state == NSControlStateValueOn) { is = it; break; }
            CGFloat y = is ? top + 2 : foot + 4;
            [m popUpMenuPositioningItem:is atLocation:NSMakePoint(x, on.isFlipped ? y : on.bounds.size.height - y) inView:on];
            return;
        }
        if (!e) return;
        if (m.numberOfItems && on && e.window == on.window) [NSMenu popUpContextMenu:m withEvent:e forView:on];
    }
}

// For a check, without a window and without a menu: so long the main thread is where an open menu or a window that is being pulled holds it, in the
// Mac's own round for those. Gives back how often a timer of the common modes came meanwhile.
static void came(CFRunLoopTimerRef t, void *n) { (void)t; ++*(uint64_t *)n; }
uint64_t pz_menu_tracks(uint64_t ms) {
    if (!NSThread.isMainThread) return 0;
    uint64_t n = 0; CFRunLoopTimerContext c = { 0, &n, NULL, NULL, NULL }; CFStringRef mode = (__bridge CFStringRef)NSEventTrackingRunLoopMode;
    CFRunLoopTimerRef t = CFRunLoopTimerCreate(NULL, CFAbsoluteTimeGetCurrent() + 0.001, 0.001, 0, 0, came, &c);
    CFRunLoopAddCommonMode(CFRunLoopGetMain(), mode); CFRunLoopAddTimer(CFRunLoopGetMain(), t, kCFRunLoopCommonModes);
    CFRunLoopRunInMode(mode, (double)ms / 1000, false);
    CFRunLoopTimerInvalidate(t); CFRelease(t);
    return n;
}

// The next thing that was picked: its number, and its text in `out`, whose length is in the upper half. 0: nothing.
uint64_t pz_menu_take(uint8_t *out, size_t n) {
    if (!NSThread.isMainThread || !waiting.count) return 0;
    @autoreleasepool {
        NSArray *q = waiting.firstObject;
        [waiting removeObjectAtIndex:0];
        NSData *d = [q[1] dataUsingEncoding:NSUTF8StringEncoding];
        // A path that does not fit is not a path.
        if (d.length > n) return 0;
        memcpy(out, d.bytes, d.length);
        return [q[0] unsignedLongLongValue] | ((uint64_t)d.length << 32);
    }
}

// The program, the Mac and the window, a line for each: no name of anybody or anything.
uint64_t pz_menu_day_and_time(int64_t seconds, uint8_t *out, size_t n) {
    @autoreleasepool {
        NSString *s = [NSDateFormatter localizedStringFromDate:[NSDate dateWithTimeIntervalSince1970:seconds] dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle];
        NSData *d = [s dataUsingEncoding:NSUTF8StringEncoding];
        if (d.length > n) return 0;
        memcpy(out, d.bytes, d.length);
        return d.length;
    }
}

uint64_t pz_menu_report_machine(uint8_t *out, size_t n) {
    @autoreleasepool {
        NSString *trial = NSProcessInfo.processInfo.environment[@"PHYZOME_TRIAL"];
        NSString *version = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"without its app";
        char model[64] = "";
        size_t m = sizeof model;
        if (sysctlbyname("hw.model", model, &m, NULL, 0)) model[0] = 0;
        model[sizeof model - 1] = 0;
        NSMutableString *s = [NSMutableString stringWithFormat:@"%@ %@%@\nmacOS %@, %s", named, version, trial.length ? [NSString stringWithFormat:@" (%@)", trial] : @"", NSProcessInfo.processInfo.operatingSystemVersionString, model];
        NSWindow *w = NSThread.isMainThread && NSApp ? pz_window_ours() : nil;
        if (w) [s appendFormat:@"\nThe window: %.0f by %.0f points, %.0f pixels for each", w.frame.size.width, w.frame.size.height, w.backingScaleFactor];
        NSData *d = [s dataUsingEncoding:NSUTF8StringEncoding];
        if (d.length > n) return 0;
        memcpy(out, d.bytes, d.length);
        return d.length;
    }
}

// The report, to read, add to and copy.
NSAlert *pz_menu_report_window(NSString *text) {
    NSAlert *a = [NSAlert new];
    a.messageText = @"Report a Problem";
    a.informativeText = @"Nothing is sent. Read this, write at the top what happened, and paste it into a message of your own.";
    NSScrollView *roll = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 0, 440, 280)];
    NSTextView *t = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 0, 424, 280)];
    t.string = text;
    t.font = [NSFont systemFontOfSize:12];
    t.richText = NO;
    t.allowsUndo = YES;
    t.verticallyResizable = YES;
    t.autoresizingMask = NSViewWidthSizable;
    t.textContainerInset = NSMakeSize(4, 6);
    roll.documentView = t;
    roll.hasVerticalScroller = YES;
    roll.borderType = NSBezelBorder;
    a.accessoryView = roll;
    [a addButtonWithTitle:@"Copy"];
    [a addButtonWithTitle:@"Close"].keyEquivalent = @"\033";
    a.window.initialFirstResponder = t;
    // Behind the question, where the person writes.
    NSRange first = [text rangeOfString:@"\n\n"];
    if (first.location != NSNotFound) t.selectedRange = NSMakeRange(first.location + 2, 0);
    return a;
}

// Export Song: what the panel says, which grows while it is open, with Solo or Mute on the choice between all tracks and what is heard, and where the end of
// the song was kept though nothing sounds there, the shorter file.
@interface PzAudio : NSObject
@property(strong) NSArray<NSString *> *says;  // the name, of all tracks, of what is heard now, and of both without the end
@property(strong) NSPopUpButton *which;  // its tags: all tracks, what is heard now, the loop exactly, the loop ringing out
@property(strong) NSPopUpButton *kind;   // a WAV, or a small M4A
@property(strong) NSButton *cut;
@end
@implementation PzAudio
- (NSInteger)what { return self.which ? self.which.selectedTag : 0; }
- (BOOL)solo { return self.what == 1; }
- (NSString *)ending { return self.kind.indexOfSelectedItem == 1 ? @"m4a" : @"wav"; }
- (NSString *)at:(NSUInteger)k { return k < self.says.count ? self.says[k] : @""; }
- (BOOL)cuts { return self.cut.enabled && self.cut.state == NSControlStateValueOn; }
- (NSString *)now {
    NSString *s = [self at:self.what > 1 ? self.what + 3 : (self.solo ? 2 : 1) + (self.cuts ? 2 : 0)];
    return self.kind.indexOfSelectedItem == 1 ? [s stringByReplacingOccurrencesOfString:@"as a WAV file" withString:@"as a small file"] : s;
}
// "-": it is not known yet whether there is anything to leave out.
- (void)may { self.cut.enabled = self.what < 2 && [self at:self.solo ? 4 : 3].length > 1; }
- (void)chose:(id)sender { (void)sender; [self may]; if ([asking isKindOfClass:NSSavePanel.class]) ((NSSavePanel *)asking).message = self.now; }
- (void)turned:(id)sender {
    [self chose:sender];
    if (![asking isKindOfClass:NSSavePanel.class]) return;
    NSSavePanel *p = (NSSavePanel *)asking;
    NSString *name = p.nameFieldStringValue, *end = name.pathExtension.lowercaseString;
    if ([end isEqualToString:@"wav"] || [end isEqualToString:@"m4a"]) name = name.stringByDeletingPathExtension;
    p.allowedContentTypes = @[ [UTType typeWithFilenameExtension:self.ending] ];
    p.nameFieldStringValue = [name stringByAppendingPathExtension:self.ending];
}
// A word and what can be chosen beside it. Gives back how far to the right it goes.
- (CGFloat)put:(NSString *)s with:(NSPopUpButton *)b in:(NSView *)v at:(CGFloat)y {
    NSTextField *word = [NSTextField labelWithString:s];
    word.alignment = NSTextAlignmentRight;
    word.frame = NSMakeRect(20, y + 5, 52, 17);
    b.target = self;
    [b sizeToFit];
    [b setFrameOrigin:NSMakePoint(78, y)];
    [v addSubview:word];
    [v addSubview:b];
    return 78 + b.frame.size.width + 20;
}
@end
static PzAudio *audio;

// Also for a check without a window.
NSView *pz_menu_audio_view(NSString *text) {
    audio = [PzAudio new];
    audio.says = [text componentsSeparatedByString:@"\n"];
    BOOL solo = [audio at:2].length > 0, cut = [audio at:3].length + [audio at:4].length > 0, turns = [audio at:5].length > 0, rings = [audio at:6].length > 0;
    BOOL many = solo || turns;
    NSView *v = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 100, 46 + (many ? 30 : 0) + (cut ? 28 : 0))];
    CGFloat wide = 0, y = cut ? 38 : 10;
    audio.kind = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [audio.kind addItemsWithTitles:@[ @"WAV, for Every Music Program", @"M4A, Small, to Send" ]];
    audio.kind.action = @selector(turned:);
    wide = [audio put:@"As:" with:audio.kind in:v at:y];
    if (many) {
        audio.which = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
        NSString *names[] = { solo ? @"All Tracks" : @"Whole Song", @"Only What Is Heard Now", @"Only the Loop, Exactly", @"Only the Loop, Ringing Out" };
        BOOL there[] = { YES, solo, turns, rings };
        for (int k = 0; k < 4; k++) if (there[k]) { [audio.which addItemWithTitle:names[k]]; audio.which.lastItem.tag = k; }
        audio.which.action = @selector(chose:);
        wide = MAX(wide, [audio put:@"Export:" with:audio.which in:v at:y + 30]);
    }
    if (cut) {
        audio.cut = [NSButton checkboxWithTitle:@"Leave Out the Silence at the End" target:audio action:@selector(chose:)];
        [audio.cut sizeToFit];
        [audio.cut setFrameOrigin:NSMakePoint(20, 14)];
        [v addSubview:audio.cut];
        wide = MAX(wide, audio.cut.frame.size.width + 40);
    }
    [v setFrameSize:NSMakeSize(wide, v.frame.size.height)];
    [audio may];
    return v;
}
NSString *pz_menu_audio_now(void) { return audio.now; }

// More is known of the file while the panel is open.
void pz_menu_says(const uint8_t *at, size_t n) {
    if (!NSThread.isMainThread || !audio) return;
    @autoreleasepool { audio.says = [text_of(at, n) componentsSeparatedByString:@"\n"]; [audio chose:nil]; }
}

// Save Sound for Sharing: the name in the first line, what is in the file in the second. Over a file with this name the Mac itself asks.
// Also for a check without a window.
NSSavePanel *pz_menu_share_panel(NSString *text) {
    NSArray<NSString *> *f = [text componentsSeparatedByString:@"\n"];
    NSSavePanel *p = NSSavePanel.savePanel;
    p.title = @"Save Sound for Sharing";
    p.message = f.count > 1 ? f[1] : @"";
    p.prompt = @"Save";
    p.nameFieldLabel = @"Name:";
    p.showsTagField = NO;
    p.nameFieldStringValue = f[0];
    UTType *sound = [UTType typeWithFilenameExtension:@"phyzome" conformingToType:UTTypeJSON];
    if (sound) p.allowedContentTypes = @[ sound ];
    p.canCreateDirectories = YES;
    return p;
}

// Before there is a window: why there will be none.
void pz_menu_cannot_begin(const uint8_t *at, size_t n) {
    @autoreleasepool {
        NSArray<NSString *> *f = [text_of(at, n) componentsSeparatedByString:@"\n"];
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        NSAlert *a = [NSAlert new];
        a.alertStyle = NSAlertStyleCritical;
        if (f.count) named = f[0];
        a.messageText = [named stringByAppendingString:@" cannot begin a song"];
        NSString *why = f.count > 1 ? f[1] : @"";
        if (why.length) why = [[why substringToIndex:1].uppercaseString stringByAppendingString:[why substringFromIndex:1]];
        a.informativeText = [NSString stringWithFormat:@"%@.\n\n%@", why, f.count > 2 ? f[2] : @""];
        [a addButtonWithTitle:@"Quit"];
        [NSApp activateIgnoringOtherApps:YES];
        [a runModal];
    }
}

static void done(void) { asking = nil; [pz_window_ours() makeKeyWindow]; }

// The Mac's own panels. They do not stop Studio's loop: the song plays on, and the answer comes by pz_menu_take. Cancel says nothing.
void pz_menu_ask(uint64_t what, const uint8_t *at, size_t n) {
    if (!NSThread.isMainThread || asking) return;
    @autoreleasepool {
        static PzPlace *place;
        if (!place) place = [PzPlace new];
        NSString *name = text_of(at, n);
        NSWindow *on = pz_window_ours();
        if (what == OPEN) {
            NSOpenPanel *p = NSOpenPanel.openPanel;
            p.message = @"Choose the song.json of a song, or a PHYZOME file with a sound";
            p.canChooseDirectories = NO;
            p.allowsMultipleSelection = NO;
            UTType *sound = [UTType typeWithFilenameExtension:@"phyzome" conformingToType:UTTypeJSON];
            p.allowedContentTypes = sound ? @[ UTTypeJSON, sound ] : @[ UTTypeJSON ];
            asking = p;
            [p beginWithCompletionHandler:^(NSModalResponse r) { if (r == NSModalResponseOK && p.URL) say(OPEN_THIS, p.URL.path); done(); }];
        } else if (what == BRING) {
            NSOpenPanel *p = NSOpenPanel.openPanel;
            p.message = @"Choose sound files. They are copied into the song.";
            p.prompt = @"Bring In";
            p.canChooseDirectories = NO;
            p.allowsMultipleSelection = YES;
            p.allowedContentTypes = @[ UTTypeAudio ];
            asking = p;
            [p beginWithCompletionHandler:^(NSModalResponse r) { if (r == NSModalResponseOK) for (NSURL *u in p.URLs) say(BROUGHT, u.path); done(); }];
        } else if (what == PLACE || what == RENAME) {
            // The name of now, and the folder the song's own stands in.
            NSArray<NSString *> *f = [name componentsSeparatedByString:@"\n"];
            NSURL *in = [NSURL fileURLWithPath:f.lastObject isDirectory:YES];
            NSSavePanel *p = NSSavePanel.savePanel;
            p.title = what == PLACE ? @"Save Song" : @"Rename Song";
            p.prompt = what == PLACE ? @"Save" : @"Rename";
            p.nameFieldLabel = @"Name:";
            p.nameFieldStringValue = f[0];
            p.directoryURL = in;
            p.canCreateDirectories = YES;
            place.own = [in URLByAppendingPathComponent:f[0] isDirectory:YES];
            p.delegate = place;
            asking = p;
            [p beginWithCompletionHandler:^(NSModalResponse r) { if (r == NSModalResponseOK && p.URL) say(PLACE, p.URL.path.precomposedStringWithCanonicalMapping); done(); }];
        } else if (what == CREATE || what == COPY) {
            place.own = nil;
            NSSavePanel *p = NSSavePanel.savePanel;
            p.title = what == CREATE ? @"New Song" : @"Save a Copy";
            p.message = what == CREATE ? @"A folder with this name is made for the song and its versions." : @"A folder with this name is made for the copy. You stay in this song.";
            p.prompt = what == CREATE ? @"Create" : @"Save";
            p.nameFieldLabel = @"Name:";
            p.nameFieldStringValue = name;
            p.canCreateDirectories = YES;
            p.delegate = place;
            asking = p;
            [p beginWithCompletionHandler:^(NSModalResponse r) { if (r == NSModalResponseOK && p.URL) say(what, p.URL.path.precomposedStringWithCanonicalMapping); done(); }];
        } else if (what == AUDIO) {
            // The name, and under it how long the file will be and what it will lack. Over a file with this name the Mac itself asks.
            NSView *choice = pz_menu_audio_view(name);
            NSSavePanel *p = NSSavePanel.savePanel;
            p.title = @"Export Song";
            p.message = audio.now;
            p.accessoryView = choice;
            p.prompt = @"Export";
            p.nameFieldLabel = @"Name:";
            p.nameFieldStringValue = audio.says[0];
            p.allowedContentTypes = @[ UTTypeWAV ];
            p.canCreateDirectories = YES;
            asking = p;
            [p beginWithCompletionHandler:^(NSModalResponse r) { if (r == NSModalResponseOK && p.URL) say(audio.what > 1 ? (audio.what == 2 ? AUDIO_LOOP : AUDIO_LOOP_RINGS) : audio.cuts ? (audio.solo ? AUDIO_SOLO_SHORT : AUDIO_SHORT) : audio.solo ? AUDIO_SOLO : AUDIO, p.URL.path); audio = nil; done(); }];
        } else if (what == SHARE) {
            NSSavePanel *p = pz_menu_share_panel(name);
            asking = p;
            [p beginWithCompletionHandler:^(NSModalResponse r) { if (r == NSModalResponseOK && p.URL) say(SHARE, p.URL.path.precomposedStringWithCanonicalMapping); done(); }];
        } else if (what == NOTHING_YET && on) {
            NSAlert *a = [NSAlert new];
            a.messageText = @"There is nothing to save yet";
            a.informativeText = @"Play or record something first. Then the song can be exported.";
            [a addButtonWithTitle:@"OK"];
            asking = a.window;
            [a beginSheetModalForWindow:on completionHandler:^(NSModalResponse r) { (void)r; done(); }];
        } else if (what == REPORT && on) {
            NSAlert *a = pz_menu_report_window(name);
            NSTextView *t = ((NSScrollView *)a.accessoryView).documentView;
            asking = a.window;
            [a beginSheetModalForWindow:on completionHandler:^(NSModalResponse r) {
                if (r == NSAlertFirstButtonReturn) {
                    [NSPasteboard.generalPasteboard clearContents];
                    if ([NSPasteboard.generalPasteboard setString:t.string forType:NSPasteboardTypeString]) say(REPORT, @"");
                }
                done();
            }];
        } else if (what == NAME && on) {
            NSAlert *a = [NSAlert new];
            a.messageText = @"Name This Version";
            a.informativeText = @"The song as it is now is kept under this name.";
            NSTextField *f = [[NSTextField alloc] initWithFrame:NSMakeRect(0, 0, 260, 24)];
            a.accessoryView = f;
            [a addButtonWithTitle:@"Save"];
            [a addButtonWithTitle:@"Cancel"];
            a.window.initialFirstResponder = f;
            asking = a.window;
            [a beginSheetModalForWindow:on completionHandler:^(NSModalResponse r) { if (r == NSAlertFirstButtonReturn) say(NAME, f.stringValue); done(); }];
        }
    }
}

// A finished file in the Finder.
void pz_menu_show(const uint8_t *at, size_t n) {
    if (!NSThread.isMainThread) return;
    @autoreleasepool { [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[ [NSURL fileURLWithPath:text_of(at, n)] ]]; }
}

// This song was opened: the first in Open Recent. The Mac keeps the list, for an app with an identifier only.
void pz_menu_opened(const uint8_t *at, size_t n) {
    if (!NSThread.isMainThread || !NSBundle.mainBundle.bundleIdentifier) return;
    @autoreleasepool { [NSDocumentController.sharedDocumentController noteNewRecentDocumentURL:[NSURL fileURLWithPath:text_of(at, n)]]; }
}

// The song that was open last and is still there: the length of its path in `out`, or 0.
uint64_t pz_menu_last(uint8_t *out, size_t n) {
    if (!NSThread.isMainThread || !NSBundle.mainBundle.bundleIdentifier) return 0;
    @autoreleasepool {
        for (NSURL *u in NSDocumentController.sharedDocumentController.recentDocumentURLs) {
            NSData *d = [u.path dataUsingEncoding:NSUTF8StringEncoding];
            if (d.length > n || ![u checkResourceIsReachableAndReturnError:nil]) continue;
            memcpy(out, d.bytes, d.length);
            return d.length;
        }
        return 0;
    }
}

// Another song comes in a new window: 0 remembers where this one stands, 1 puts the new one there.
void pz_window_place(uint64_t put) {
    static NSRect was;
    if (!NSThread.isMainThread) return;
    @autoreleasepool {
        NSWindow *w = pz_window_ours();
        // This song is left: a question about it ends with it, as if by Cancel.
        if (!put && asking) {
            if ([asking isKindOfClass:NSSavePanel.class]) [(NSSavePanel *)asking cancel:nil];
            else if (asking.sheetParent) [asking.sheetParent endSheet:asking returnCode:NSModalResponseCancel];
            asking = nil;
        }
        if (!put) was = NSZeroRect;
        if (!w || (w.styleMask & NSWindowStyleMaskFullScreen)) return;
        if (!put) was = w.frame;
        else if (was.size.width > 0) [w setFrame:was display:YES];
    }
}

// Let go over the window: where, and what.
void pz_menu_dropped(NSString *path, CGFloat x, CGFloat y, BOOL sound) { if (sound) say(DROPPED, [NSString stringWithFormat:@"%.1f %.1f %@", x, y, path]); else say(OPEN_THIS, path); }

// A song dropped on the app or opened with it comes as a message to the toolkit's own object, which has no ear for it.
static void open_files(id me, SEL cmd, NSApplication *app, NSArray<NSString *> *names) {
    (void)me; (void)cmd;
    // One song at most; of PHYZOME files each is put in, one after the other.
    BOOL song = NO;
    for (NSString *n in names) { BOOL sound = [n.pathExtension caseInsensitiveCompare:@"phyzome"] == NSOrderedSame; if (sound || !song) say(OPEN_THIS, n); if (!sound) song = YES; }
    [app replyToOpenOrPrint:NSApplicationDelegateReplySuccess];
}
__attribute__((constructor)) static void listen_for_files(void) {
    Class c = objc_getClass("UiAppDelegate");
    if (c) class_addMethod(c, @selector(application:openFiles:), (IMP)open_files, "v@:@@");
}
