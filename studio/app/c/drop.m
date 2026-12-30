// A sound file is pulled from the Finder and let go over the window. Where it was let go goes with its path to Studio, as if it had
// been chosen in the panel. A window hands what is pulled over it to its delegate.
#import <AppKit/AppKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/runtime.h>
#include <stdint.h>

NSWindow *pz_window_ours(void);                                         // window.m
void pz_menu_dropped(NSString *path, CGFloat x, CGFloat y, BOOL sound);  // menu.m

// What of it can come in: sounds, and PHYZOME files.
static NSArray<NSURL *> *files_of(id<NSDraggingInfo> from) {
    NSMutableArray *all = [NSMutableArray new];
    NSArray *urls = [from.draggingPasteboard readObjectsForClasses:@[ NSURL.class ] options:@{ NSPasteboardURLReadingFileURLsOnlyKey : @YES }];
    for (NSURL *u in urls) {
        UTType *t = [UTType typeWithFilenameExtension:u.pathExtension];
        if ([t conformsToType:UTTypeAudio] || [u.pathExtension.lowercaseString isEqualToString:@"phyzome"]) [all addObject:u];
    }
    return all;
}
static NSDragOperation over(id me, SEL cmd, id<NSDraggingInfo> from) { (void)me; (void)cmd; return files_of(from).count ? NSDragOperationCopy : NSDragOperationNone; }
static BOOL dropped(id me, SEL cmd, id<NSDraggingInfo> from) {
    (void)me; (void)cmd;
    if (!files_of(from).count) return NO;
    // With one that can come in go those that cannot, so that Studio names them.
    NSArray<NSURL *> *all = [from.draggingPasteboard readObjectsForClasses:@[ NSURL.class ] options:@{ NSPasteboardURLReadingFileURLsOnlyKey : @YES }];
    NSView *on = from.draggingDestinationWindow.contentView;
    if (!all.count || !on) return NO;
    NSPoint p = [on convertPoint:from.draggingLocation fromView:nil];
    for (NSURL *u in all) pz_menu_dropped(u.path, p.x, on.isFlipped ? p.y : on.bounds.size.height - p.y, ![u.pathExtension.lowercaseString isEqualToString:@"phyzome"]);
    return YES;
}

// Once for each window; asked again it does nothing.
static char has;
void pz_window_takes_files(void) {
    if (!NSThread.isMainThread) return;
    @autoreleasepool {
        NSWindow *w = pz_window_ours();
        if (!w || !w.delegate || objc_getAssociatedObject(w, &has)) return;
        Class c = object_getClass(w.delegate);
        class_addMethod(c, @selector(draggingEntered:), (IMP)over, "Q@:@");
        class_addMethod(c, @selector(draggingUpdated:), (IMP)over, "Q@:@");
        class_addMethod(c, @selector(performDragOperation:), (IMP)dropped, "B@:@");
        [w registerForDraggedTypes:@[ NSPasteboardTypeFileURL ]];
        objc_setAssociatedObject(w, &has, @YES, OBJC_ASSOCIATION_RETAIN);
    }
}
