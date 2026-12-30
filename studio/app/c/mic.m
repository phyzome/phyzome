// The Mac's question whether this program may hear a microphone, and the folder the app lies in. Opens no input.
#import <AVFoundation/AVFoundation.h>
#import <CoreAudio/CoreAudio.h>
#include <stdint.h>
#include <string.h>

// 0 nobody was asked yet, 1 not allowed by whoever looks after this Mac, 2 refused, 3 allowed.
uint64_t pz_mic_may(void) { @autoreleasepool { return (uint64_t)[AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeAudio]; } }
// The Mac asks the person; the answer is seen in pz_mic_may. Without the sentence in the app the Mac would end the program.
uint64_t pz_mic_ask(void) {
    @autoreleasepool {
        if (![NSBundle.mainBundle objectForInfoDictionaryKey:@"NSMicrophoneUsageDescription"]) return 0;
        [AVCaptureDevice requestAccessForMediaType:AVMediaTypeAudio completionHandler:^(BOOL yes) { (void)yes; }];
        return 1;
    }
}
// The folder in which the app lies; nothing if this is no app.
uint64_t pz_mic_home(uint8_t *out, size_t n) {
    @autoreleasepool {
        NSString *at = NSBundle.mainBundle.bundlePath;
        if (![at.pathExtension isEqual:@"app"]) return 0;
        const char *s = at.stringByDeletingLastPathComponent.fileSystemRepresentation;
        size_t k = strlen(s);
        if (k > n) return 0;
        memcpy(out, s, k);
        return k;
    }
}
// Whether this device has no cable, by the way it says it is connected. Only asked, never opened.
uint64_t pz_mic_air(const uint8_t *uid, size_t n) {
    @autoreleasepool {
        NSString *name = [[NSString alloc] initWithBytes:uid length:n encoding:NSUTF8StringEncoding];
        if (!name.length) return 0;
        CFStringRef q = (__bridge CFStringRef)name;
        AudioDeviceID id = 0;
        UInt32 size = sizeof id, way = 0;
        AudioObjectPropertyAddress a = { kAudioHardwarePropertyTranslateUIDToDevice, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain };
        if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &a, sizeof q, &q, &size, &id) != noErr || !id) return 0;
        a.mSelector = kAudioDevicePropertyTransportType;
        size = sizeof way;
        if (AudioObjectGetPropertyData(id, &a, 0, NULL, &size, &way) != noErr) return 0;
        return way == kAudioDeviceTransportTypeBluetooth || way == kAudioDeviceTransportTypeBluetoothLE || way == kAudioDeviceTransportTypeAirPlay;
    }
}
// The choice of last time, kept by the Mac for this app alone.
void pz_settings_chosen(void);  // settings.m
static NSString *const LAST = @"last input and headphones";
void pz_mic_keep(const uint8_t *at, size_t n) {
    @autoreleasepool {
        NSString *s = [[NSString alloc] initWithBytes:at length:n encoding:NSUTF8StringEncoding];
        if (s && NSBundle.mainBundle.bundleIdentifier) { [NSUserDefaults.standardUserDefaults setObject:s forKey:LAST]; pz_settings_chosen(); }
    }
}
uint64_t pz_mic_kept(uint8_t *out, size_t n) {
    @autoreleasepool {
        NSData *d = NSBundle.mainBundle.bundleIdentifier ? [[NSUserDefaults.standardUserDefaults stringForKey:LAST] dataUsingEncoding:NSUTF8StringEncoding] : nil;
        if (!d.length || d.length > n) return 0;
        memcpy(out, d.bytes, d.length);
        return d.length;
    }
}
