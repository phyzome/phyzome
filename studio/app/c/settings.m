// The window Settings: a panel of the Mac with four menus. What stands in them are rows of the one menu table, and a pick goes the way
// a pick in the menu bar goes, so that both always say the same. Nothing is opened by looking at it.
#import <AppKit/AppKit.h>
#include <stdint.h>
#include <unistd.h>

void pz_menu_say(uint64_t id, NSString *text);  // menu.m

// As the heads are called in the table, and what stands before the menu here.
static NSString *const HEADS[] = { @"Settings Input", @"Settings Headphones", @"Count In", @"Appearance" };
static NSString *const WORDS[] = { @"Input:", @"Headphones:", @"Clicks before recording:", @"Appearance:" };
enum { MANY = 4 };

@interface PzSettings : NSObject
@property(strong) NSPanel *panel;  // a panel, for `pz_window_ours` takes the first window that is none for the song's
@property(strong) NSArray<NSPopUpButton *> *menus;
@property(strong) NSArray<NSArray<NSString *> *> *rows;
@end
@implementation PzSettings
- (void)pick:(NSMenuItem *)it { pz_menu_say((uint64_t)it.tag, it.title); }
- (NSView *)made {
    NSMutableArray *lines = [NSMutableArray new], *menus = [NSMutableArray new];
    for (int k = 0; k < MANY; k++) {
        NSPopUpButton *b = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
        b.autoenablesItems = NO;
        b.accessibilityLabel = [WORDS[k] substringToIndex:WORDS[k].length - 1];
        [b.widthAnchor constraintEqualToConstant:260].active = YES;
        [menus addObject:b];
        [lines addObject:@[ [NSTextField labelWithString:WORDS[k]], b ]];
    }
    self.menus = menus;
    NSGridView *g = [NSGridView gridViewWithViews:lines];
    [g columnAtIndex:0].xPlacement = NSGridCellPlacementTrailing;
    g.rowAlignment = NSGridRowAlignmentFirstBaseline;
    g.rowSpacing = 12;
    g.columnSpacing = 8;
    g.translatesAutoresizingMaskIntoConstraints = NO;
    NSView *v = [NSView new];
    [v addSubview:g];
    [NSLayoutConstraint activateConstraints:@[ [g.leadingAnchor constraintEqualToAnchor:v.leadingAnchor constant:24], [g.trailingAnchor constraintEqualToAnchor:v.trailingAnchor constant:-24], [g.topAnchor constraintEqualToAnchor:v.topAnchor constant:22], [g.bottomAnchor constraintEqualToAnchor:v.bottomAnchor constant:-22] ]];
    [v setFrameSize:v.fittingSize];
    return v;
}
- (void)fill {
    for (int k = 0; k < MANY; k++) {
        NSMenu *m = [NSMenu new];
        m.autoenablesItems = NO;
        NSMenuItem *is = nil;
        NSString *head = [HEADS[k] stringByAppendingString:@"/"];
        for (NSArray<NSString *> *f in self.rows) {
            if (![f[2] hasPrefix:head]) continue;
            NSMenuItem *it = [m addItemWithTitle:[f[2] substringFromIndex:head.length] action:@selector(pick:) keyEquivalent:@""];
            it.target = self;
            it.tag = f[1].integerValue;
            it.enabled = [f[5] isEqualToString:@"1"];
            if ([f[6] isEqualToString:@"1"]) is = it;
        }
        if (!is) { is = [m insertItemWithTitle:@"Not Chosen" action:nil keyEquivalent:@"" atIndex:0]; is.enabled = NO; }
        self.menus[k].menu = m;
        [self.menus[k] selectItem:is];
    }
}
- (void)show:(id)sender {
    if (!self.panel) {
        NSView *v = [self made];
        self.panel = [[NSPanel alloc] initWithContentRect:v.frame styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:YES];
        self.panel.contentView = v;
        self.panel.title = @"Settings";
        self.panel.hidesOnDeactivate = NO;
        self.panel.releasedWhenClosed = NO;
        [self.panel center];
        [self fill];
    }
    [self.panel makeKeyAndOrderFront:sender];
}
@end

static PzSettings *settings;
static PzSettings *ours(void) { if (!settings) settings = [PzSettings new]; return settings; }

NSMenuItem *pz_settings_item(void) {
    NSMenuItem *it = [[NSMenuItem alloc] initWithTitle:@"Settings\u2026" action:@selector(show:) keyEquivalent:@","];
    it.target = ours();
    return it;
}
// It is in front: the keys of the menu bar are not for the song then.
BOOL pz_settings_front(void) { return settings.panel.isKeyWindow; }
// The rows of the table, each time they have changed. A menu that is open just then stays as it is until the next time.
void pz_settings_rows(NSArray<NSArray<NSString *> *> *rows) {
    ours().rows = rows;
    if (settings.menus) [settings fill];
}
// What stands in it, for a check without a window.
NSView *pz_settings_view(void) { NSView *v = [ours() made]; [settings fill]; return v; }

// Something was chosen that is to be there the next time. The Mac writes it by itself and tells nobody when it cannot.
static BOOL chosen_now;
void pz_settings_chosen(void) { chosen_now = YES; }
// 1, and only once: what was chosen will be forgotten, for the Mac may not write the file `at`; without one, this app's own. It is
// written anew beside the old one, so its folder counts too. Only looked at, never touched.
uint64_t pz_settings_lost(const uint8_t *at, size_t n) {
    static BOOL said;
    if (!chosen_now || said) return 0;
    chosen_now = NO;
    @autoreleasepool {
        NSString *id = NSBundle.mainBundle.bundleIdentifier;
        NSString *file = n ? [[NSString alloc] initWithBytes:at length:n encoding:NSUTF8StringEncoding] : id ? [NSString stringWithFormat:@"%@/Library/Preferences/%@.plist", NSHomeDirectory(), id] : nil;
        if (!file) return 0;
        BOOL there = access(file.fileSystemRepresentation, F_OK) == 0;
        if (access(file.stringByDeletingLastPathComponent.fileSystemRepresentation, W_OK) == 0 && (!there || access(file.fileSystemRepresentation, W_OK) == 0)) return 0;
        said = YES;
        return 1;
    }
}

// How many bars are clicked before a take, kept by the Mac for this app alone. `chosen`: 0 only asks, else the bars and one more; it is given back so too, 0 for never chosen.
static NSString *const BARS = @"bars of clicks before recording";
uint64_t pz_settings_bars(uint64_t chosen) {
    if (!NSBundle.mainBundle.bundleIdentifier) return 0;
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    if (chosen > 0 && chosen < 4) { [d setInteger:(NSInteger)chosen forKey:BARS]; pz_settings_chosen(); }
    NSInteger n = [d integerForKey:BARS];
    return n > 0 && n < 4 ? (uint64_t)n : 0;
}
