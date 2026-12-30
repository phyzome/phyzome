// The plugin, as Audio Unit (AUv2) and VST3: what its files share.
//   sound.m   opens sounds, knows their knobs, keeps them in a project
//   play.m    the sound thread: keys, wheel, pedal, song place, other rates
//   unit.m    what a host calls, as an Audio Unit
//   vst.mm    what a host calls, as a VST3; names.h goes in front of its files
//   flower.m  the picture and the ear it dances by
//   window.m  the window
#import <Cocoa/Cocoa.h>
#import <AudioToolbox/AudioToolbox.h>
#import <AudioToolbox/AUCocoaUIView.h>
#include <os/lock.h>
#include <stdatomic.h>

#define KNOBS 64
#define KEYS 128
#define EVENTS 4096
#define SLICE 16384   // the longest slice a host may ask for
#define ROW 16        // the engine works in rows of so many frames, 48,000 frames a second
#define TAPS 64
#define PHASES 512
#define EAR 8192
#define TOP 0.98f     // nothing louder leaves the plugin

typedef struct {
  char id[64], name[64], unit[16], less[32], more[32]; // less, more: what its two ends are called
  float low, high, start, was;                         // start: home. was: where the sound itself has it
  bool logs; int main;                                 // main: its place among the few, from 1; 0: behind "More"
  int index; AudioUnitParameterID param;               // index: in the engine. param: from its id alone, so the same in every sound
  _Atomic float value; atomic_bool turned;
} Knob;
typedef struct { uint64_t engine; int knobs; Knob knob[KNOBS]; char *preset, *title, *maker, *ready; double gain, bpm; UInt32 number; } Sound; // bpm: the tempo its engine is at

typedef enum { DOWN, UP, PEDAL, BEND, OFF, SILENCE, TURN } What;
typedef struct { double at; What what; int key; float value; UInt32 param; } Event; // at: in frames of the slice, then in engine frames since the start
typedef struct { AudioUnitPropertyID id; AudioUnitPropertyListenerProc f; void *u; } Hear;
typedef struct { AURenderCallback f; void *u; } Tell;

typedef struct {
  AudioComponentPlugInInterface face; AudioComponentInstance me; AudioComponentDescription kind; atomic_int holders; atomic_bool closed;
  // `play` holds whoever has the engine in hand; `table` whoever looks at the knobs. Only ever for a moment. `play` is taken first.
  os_unfair_lock play, table, notes;
  Sound *now, *next, *shown, *gone[64]; int many_gone; // plays; waits for its turn; the one the host and the window see; played out
  UInt32 count; atomic_uint swaps; NSString *preset_name;
  double rate; UInt32 most; atomic_bool ready; OSStatus last; HostCallbackInfo host; bool offline;
  // the sound thread's own
  Event in[EVENTS], wait[EVENTS]; int ins, waits; bool lost;
  float held[KEYS]; bool pedal; float bend; int range, rpn;
  float *l, *r, *el, *er; int64_t outs, made, base; int have; int delay;
  double bpm; bool runs; double place; int64_t tempo_at; int fade; bool hushes, broken; float hold;
  float sinc[PHASES + 1][TAPS]; _Atomic uint64_t rendered;
  _Atomic float ear[EAR]; atomic_uint ear_at;
  Hear hear[64]; int hears; Tell tell[16]; int tells;
} Plug;

// sound.m
extern struct Engine {
  uint64_t (*open)(const char *, size_t, const char *, size_t, double, double, uint8_t *, size_t); bool (*close)(uint64_t); uint32_t (*try_it)(const char *, size_t, uint8_t *, size_t);
  bool (*play)(uint64_t, float *, size_t, float *, size_t), (*press)(uint64_t, float, float), (*release)(uint64_t, float), (*pedal)(uint64_t, bool), (*let_go)(uint64_t), (*bend)(uint64_t, float), (*turn)(uint64_t, uint32_t, float), (*stand)(uint64_t, bool), (*seek)(uint64_t, uint64_t), (*hush)(uint64_t), (*tempo)(uint64_t, double);
  uint32_t (*flower)(const char *, size_t, const char *, size_t, float *, size_t); float (*key)(const char *, size_t);
} E;
NSBundle *phyzome_bundle(void);
bool phyzome_engine(void);
NSArray<NSDictionary *> *phyzome_ready(void);                    // {id, title, kind, gain, preset}
NSDictionary *phyzome_try(NSString *text);                       // a file from anybody: {title, maker, gain, preset} or {why}. Takes a second or two
Sound *sound_open(NSDictionary *what, double bpm, NSString **why); // what: {title, maker, gain, preset, ready, knobs}
void sound_close(Sound *s);
void text_into(char *to, size_t n, const char *t);               // as much of it as fits, cut between two letters; NULL is nothing
Knob *sound_knob(Sound *s, AudioUnitParameterID param);
NSString *sound_turned(Sound *s, bool track);                    // the knobs that were moved, as the engine takes them
NSDictionary *sound_kept(Sound *s);                              // all of it, for a project
bool plug_take(Plug *p, NSDictionary *what, NSString **why);     // another sound, also while it plays
void plug_free_gone(Plug *p);
void plug_drop(Plug *p); Plug *plug_hold(Plug *p);

// play.m
void play_begin(Plug *p);
void play_reset(Plug *p);
void play_slice(Plug *p, UInt32 n);                              // into p->l and p->r; `play` is held
void play_queue(Plug *p, Event e);

// unit.m
void unit_heard(Plug *p, AudioUnitPropertyID id, AudioUnitScope s);
void unit_changed(Plug *p);
OSStatus unit_turn(Plug *p, AudioUnitParameterID id, float v, double at);

// flower.m
typedef struct { int petals; float n[188]; } Flower;
@interface PhyzomeUnitEar : NSObject
- (float)listen:(Plug *)p seconds:(double)dt;                    // how loud it is now
- (const float *)ago:(double)seconds;                            // eight bands, loudness, red or not; NULL: nothing was heard yet
@end
bool flower_of(NSString *preset, NSString *turned, Flower *f);
void flower_draw(CGContextRef g, const Flower *f, CGPoint middle, double radius, double on, PhyzomeUnitEar *ear);

// window.m
#define PLUG_POINTER 65001  // our own property: the unit itself, for its window in the same program
