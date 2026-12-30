// While somebody records the Mac does not go to sleep and does not slow this program down. The screen may go dark.
#import <Foundation/Foundation.h>
#include <stdint.h>
#include <stdio.h>
#include <unistd.h>

static id<NSObject> awake;
// Only from the window's thread; the same word twice changes nothing. When the program ends, however it does, the Mac lets go by itself.
void pz_window_awake(uint64_t on) {
    @autoreleasepool {
        if (on && !awake) awake = [NSProcessInfo.processInfo beginActivityWithOptions:NSActivityUserInitiated | NSActivityLatencyCritical reason:@"a take is being recorded"];
        if (!on && awake) { [NSProcessInfo.processInfo endActivity:awake]; awake = nil; }
    }
}

// Studio goes though a thread still waits for a disk that does not answer: nobody can end that thread, and nothing is waited for.
void pz_window_ends(uint64_t code) { fflush(stdout); _exit((int)code); }
