// For scripts/check-silent.py: loaded into the program, it stands between it and the Mac's sound. Whatever would open a sound
// device or an input, set something of a device, or ask for the microphone is written down and refused; nothing of that is handed on.
// Reading the list of devices opens nothing: it is written down and handed on. It writes "here" when it is loaded, so that the
// check sees that it stood there at all.
// What stands in the place of a call of the Mac has to take what that takes, and uses none of it.
#pragma clang diagnostic ignored "-Wunused-parameter"
#include <AudioToolbox/AudioToolbox.h>
#include <CoreAudio/CoreAudio.h>
#include <fcntl.h>
#include <objc/message.h>
#include <objc/runtime.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
static void said(const char *what) {
    const char *path = getenv("NO_DEVICE_LOG");
    int f = path ? open(path, O_WRONLY | O_CREAT | O_APPEND, 0600) : -1;
    if (f < 0) _exit(70);
    dprintf(f, "%s\n", what); close(f);
}
#define INSTEAD(name) __attribute__((used, section("__DATA,__interpose"))) static struct { const void *ours, *theirs; } i_##name = { (const void *)no_##name, (const void *)name };
#define REFUSE(name, args) static OSStatus no_##name args { said(#name); return -1; } INSTEAD(name)
REFUSE(AudioComponentInstanceNew, (AudioComponent c, AudioComponentInstance *o))
REFUSE(AudioUnitInitialize, (AudioUnit u))
REFUSE(AudioOutputUnitStart, (AudioUnit u))
REFUSE(AudioDeviceStart, (AudioObjectID d, AudioDeviceIOProcID p))
REFUSE(AudioDeviceCreateIOProcID, (AudioObjectID d, AudioDeviceIOProc p, void *c, AudioDeviceIOProcID *o))
REFUSE(AudioDeviceCreateIOProcIDWithBlock, (AudioDeviceIOProcID *o, AudioObjectID d, dispatch_queue_t q, AudioDeviceIOBlock b))
REFUSE(AudioQueueNewOutput, (const AudioStreamBasicDescription *f, AudioQueueOutputCallback c, void *u, CFRunLoopRef l, CFStringRef m, UInt32 g, AudioQueueRef *o))
REFUSE(AudioQueueNewInput, (const AudioStreamBasicDescription *f, AudioQueueInputCallback c, void *u, CFRunLoopRef l, CFStringRef m, UInt32 g, AudioQueueRef *o))
REFUSE(AudioObjectSetPropertyData, (AudioObjectID d, const AudioObjectPropertyAddress *a, UInt32 n, const void *q, UInt32 s, const void *x))
static OSStatus no_AudioObjectGetPropertyData(AudioObjectID d, const AudioObjectPropertyAddress *a, UInt32 n, const void *q, UInt32 *s, void *x) {
    if (a && a->mSelector == kAudioHardwarePropertyDevices) said("list");
    return AudioObjectGetPropertyData(d, a, n, q, s, x);
}
INSTEAD(AudioObjectGetPropertyData)
static void no_ask(id c, SEL s, id kind, id then) { said("requestAccess"); }
__attribute__((constructor)) static void here(void) {
    // The class puts its own way of asking in place when it is first used; so it is used first, and then looked at.
    Class k = objc_getClass("AVCaptureDevice"); SEL s = sel_registerName("requestAccessForMediaType:completionHandler:");
    if (!k) _exit(70);
    ((Class (*)(Class, SEL))objc_msgSend)(k, sel_registerName("class"));
    Method m = class_getClassMethod(k, s);
    if (!m) _exit(70);
    method_setImplementation(m, (IMP)no_ask);
    if (class_getMethodImplementation(object_getClass((id)k), s) != (IMP)no_ask) _exit(70);
    said("here");
}
