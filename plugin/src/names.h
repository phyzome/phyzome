// Put in front of every file of ours. The Audio Unit and this plugin may both be open in one music program, and Objective-C knows a class by its name alone:
// so ours have other names here. And what the window tells an Audio Unit's host, it tells vst.mm.
#import <Cocoa/Cocoa.h>
#import <AudioToolbox/AudioToolbox.h>
#define PhyzomeUnitKnob Phyzome3Knob
#define PhyzomeUnitView Phyzome3View
#define PhyzomeUnitButton Phyzome3Button
#define PhyzomeUnitArea Phyzome3Area
#define PhyzomeUnitEar Phyzome3Ear
#define PhyzomeUnitWindow Phyzome3Window
#define AUEventListenerNotify phyzome_tells
#define FOOT @"VST® is a registered trademark of Steinberg Media Technologies GmbH." // their rules ask for it wherever a product shows the name; the Audio Unit has no such line
#ifdef __cplusplus
extern "C"
#endif
OSStatus phyzome_tells(void *, void *, const AudioUnitEvent *);
