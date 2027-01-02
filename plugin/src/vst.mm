// What a host calls: a VST3 instrument without input and with one stereo output. The only file that knows Steinberg's kit, and of the kit only its headers.
// Everything heard and seen is in sound.m, play.m, flower.m and window.m, the same files as in the Audio Unit.
#include "pluginterfaces/base/ibstream.h"
#include "pluginterfaces/base/ipluginbase.h"
#include "pluginterfaces/gui/iplugview.h"
#include "pluginterfaces/vst/ivstaudioprocessor.h"
#include "pluginterfaces/vst/ivstcomponent.h"
#include "pluginterfaces/vst/ivsteditcontroller.h"
#include "pluginterfaces/vst/ivstevents.h"
#include "pluginterfaces/vst/ivstmidicontrollers.h"
#include "pluginterfaces/vst/ivstparameterchanges.h"
#include "pluginterfaces/vst/ivstprocesscontext.h"
#include "pluginterfaces/vst/ivstunits.h"
#include "pluginterfaces/vst/vstspeaker.h"
#import <Cocoa/Cocoa.h>
#import <AudioToolbox/AudioToolbox.h>
#import <AudioToolbox/AUCocoaUIView.h>
#include <os/lock.h>
#include <stdatomic.h>
extern "C" {
#import "plug.h"
}
@interface PhyzomeUnitView : NSView
- (instancetype)initWithPlug:(Plug *)plug;
@end
using namespace Steinberg;
class Unit;
@interface Phyzome3Link : NSObject { @public Unit *u; } @end // what waits for the main thread holds this and not the plugin, which may be gone by then
@implementation Phyzome3Link @end

// THE id. Projects find the plugin by it: it never changes, in no later version.   5D77A088-392A-42FF-B37B-4747958BCF91
static const TUID ID = INLINE_UID(0x5D77A088, 0x392A42FF, 0xB37B4747, 0x958BCF91);
#define VERSION "0.3.0"
#define WIDE 780   // as in window.m
#define HIGH 440
#define MOST_TURNS 3000 // of the 4,096 things that fit into one slice; the rest is for keys

// VST3 hands the wheel, the pedal and the like over as parameters. They keep these numbers for good, as the knobs keep theirs (sound.m makes those from their names).
enum { WHEEL = 1, PEDAL_ = 2, NOTES_OFF = 3, SOUND_OFF = 4, HANDS_OFF = 5, OWN = 5 };
static const struct { const char16_t *name; Vst::CtrlNumber midi; double start; } HAND[OWN] = {
  {u"Pitch wheel", Vst::kPitchBend, .5}, {u"Pedal", Vst::kCtrlSustainOnOff, 0}, {u"All notes off", Vst::kCtrlAllNotesOff, 0}, {u"All sound off", Vst::kCtrlAllSoundsOff, 0}, {u"Reset controllers", Vst::kCtrlResetAllCtrlers, 0}};

static double unit(double x) { return x >= 0 ? x <= 1 ? x : 1 : 0; } // not a number: 0
static double norm_of(const Knob *k, double v) { return k->high <= k->low ? 0 : unit(k->logs ? log(v / k->low) / log(k->high / (double)k->low) : (v - k->low) / ((double)k->high - k->low)); }
static double plain_of(const Knob *k, double x) { x = unit(x); if (fabs(x - norm_of(k, k->start)) < 1e-9) return k->start; /* home is home to the last digit */ return x <= 0 ? k->low : x >= 1 ? k->high : k->logs ? k->low * pow(k->high / (double)k->low, x) : k->low + ((double)k->high - k->low) * x; }
static void put16(Vst::TChar *to, NSString *s, NSUInteger most) { NSUInteger n = MIN(s.length, most - 1); [s getCharacters:(unichar *)to range:NSMakeRange(0, n)]; to[n] = 0; }
static NSDictionary *kept(Plug *p) { os_unfair_lock_lock(&p->table); NSDictionary *d = sound_kept(p->shown); os_unfair_lock_unlock(&p->table); return d; }
static bool plays(Plug *p) { uint64_t t = atomic_load(&p->rendered); return atomic_load(&p->ready) && t && clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - t < 200000000ull; }

// ---- the window's frame

class Pane final : public IPlugView {
  _Atomic uint32 holders = 1; Plug *p; PhyzomeUnitView *view = nil;
public:
  explicit Pane(Plug *plug) : p(plug_hold(plug)) {}
  ~Pane() { removed(); plug_drop(p); }
  tresult PLUGIN_API queryInterface(const TUID id, void **o) override { if (FUnknownPrivate::iidEqual(id, FUnknown_iid) || FUnknownPrivate::iidEqual(id, IPlugView_iid)) { addRef(); *o = static_cast<IPlugView *>(this); return kResultOk; } *o = nullptr; return kNoInterface; }
  uint32 PLUGIN_API addRef() override { return ++holders; }
  uint32 PLUGIN_API release() override { uint32 n = --holders; if (!n) delete this; return n; }
  tresult PLUGIN_API isPlatformTypeSupported(FIDString t) override { return t && !strcmp(t, kPlatformTypeNSView) ? kResultTrue : kResultFalse; }
  tresult PLUGIN_API attached(void *parent, FIDString t) override {
    if (!parent || view || isPlatformTypeSupported(t) != kResultTrue || atomic_load(&p->closed)) return kResultFalse;
    @autoreleasepool { view = [[PhyzomeUnitView alloc] initWithPlug:p]; if (!view) return kResultFalse; [(__bridge NSView *)parent addSubview:view]; } return kResultOk;
  }
  tresult PLUGIN_API removed() override { if (!view) return kResultFalse; @autoreleasepool { [view removeFromSuperview]; view = nil; } return kResultOk; }
  tresult PLUGIN_API onWheel(float) override { return kResultFalse; }
  tresult PLUGIN_API onKeyDown(char16, int16, int16) override { return kResultFalse; } // keys belong to the host
  tresult PLUGIN_API onKeyUp(char16, int16, int16) override { return kResultFalse; }
  tresult PLUGIN_API getSize(ViewRect *r) override { if (!r) return kInvalidArgument; *r = ViewRect(0, 0, WIDE, HIGH); return kResultOk; }
  tresult PLUGIN_API onSize(ViewRect *r) override { return r ? kResultOk : kInvalidArgument; }
  tresult PLUGIN_API onFocus(TBool) override { return kResultOk; }
  tresult PLUGIN_API setFrame(IPlugFrame *) override { return kResultOk; } // it never asks for another size
  tresult PLUGIN_API canResize() override { return kResultFalse; }
  tresult PLUGIN_API checkSizeConstraint(ViewRect *r) override { if (!r) return kInvalidArgument; r->right = r->left + WIDE; r->bottom = r->top + HIGH; return kResultOk; }
};

// ---- the plugin: its sound side, and as a part of it the side of knobs and window

class Unit final : public Vst::IComponent, public Vst::IAudioProcessor, public Vst::IProcessContextRequirements {
  struct Hands final : public Vst::IEditController, public Vst::IMidiMapping { // one object with Unit: whoever asks one for the other gets it
    Unit &u; explicit Hands(Unit &unit_) : u(unit_) {}
    tresult PLUGIN_API queryInterface(const TUID id, void **o) override { return u.queryInterface(id, o); }
    uint32 PLUGIN_API addRef() override { return u.addRef(); }
    uint32 PLUGIN_API release() override { return u.release(); }
    tresult PLUGIN_API initialize(FUnknown *c) override { return u.initialize(c); }
    tresult PLUGIN_API terminate() override { return u.terminate(); }
    // The whole sound is in the state of the sound side; both are one object, so there is nothing to tell and nothing more to keep.
    tresult PLUGIN_API setComponentState(IBStream *) override { return kResultOk; }
    tresult PLUGIN_API setState(IBStream *) override { return kResultOk; }
    tresult PLUGIN_API getState(IBStream *) override { return kResultOk; }
    int32 PLUGIN_API getParameterCount() override { Plug *p = u.p; if (!p) return 0; os_unfair_lock_lock(&p->table); int n = p->shown->knobs; os_unfair_lock_unlock(&p->table); return n + OWN; }
    tresult PLUGIN_API getParameterInfo(int32 i, Vst::ParameterInfo &o) override {
      Plug *p = u.p; if (!p || i < 0) return kInvalidArgument;
      os_unfair_lock_lock(&p->table); int n = p->shown->knobs; Vst::ParamID id = 0; char name[64], says[16]; double start = 0; if (i < n) { const Knob *k = &p->shown->knob[i]; id = k->param; text_into(name, 64, k->name); text_into(says, 16, k->unit); start = norm_of(k, k->start); } os_unfair_lock_unlock(&p->table);
      if (i >= n + OWN) return kInvalidArgument;
      memset(&o, 0, sizeof o); o.unitId = Vst::kRootUnitId;
      if (i >= n) { int h = i - n; o.id = h + 1; for (int c = 0; (o.title[c] = HAND[h].name[c]); c++) {} o.defaultNormalizedValue = HAND[h].start; o.stepCount = o.id == WHEEL ? 0 : 1; o.flags = Vst::ParameterInfo::kNoFlags; return kResultOk; }
      @autoreleasepool { o.id = id; put16(o.title, @(name) ?: @"Knob", 128); put16(o.units, @(says) ?: @"", 128); } o.defaultNormalizedValue = start; o.flags = Vst::ParameterInfo::kCanAutomate; return kResultOk;
    }
    bool knob(Vst::ParamID id, Knob &o) { Plug *p = u.p; if (!p) return false; os_unfair_lock_lock(&p->table); const Knob *k = sound_knob(p->shown, id); if (k) { memcpy(o.unit, k->unit, sizeof o.unit); o.low = k->low; o.high = k->high; o.start = k->start; o.logs = k->logs; atomic_store(&o.value, atomic_load(&k->value)); } os_unfair_lock_unlock(&p->table); return k != nullptr; }
    tresult PLUGIN_API getParamStringByValue(Vst::ParamID id, Vst::ParamValue x, Vst::String128 o) override { // as the window says it
      @autoreleasepool {
        if (id >= 1 && id <= OWN) { put16(o, id == WHEEL ? [NSString stringWithFormat:@"%+.2f", (unit(x) - .5) * 4] : x >= .5 ? @"On" : @"Off", 128); return kResultOk; }
        Knob k; if (!knob(id, k)) return kInvalidArgument;
        double v = plain_of(&k, x); NSString *s, *says = @(k.unit);
        if (!says.length) s = k.low < 0 ? [NSString stringWithFormat:@"%+.1f %%", v / fmax(fabs(k.low), fabs(k.high)) * 100] : [NSString stringWithFormat:@"%.1f %%", unit(x) * 100];
        else if ([says isEqual:@"ms"] && v >= 1000) s = [NSString stringWithFormat:@"%.3f s", v / 1000];
        else if ([says isEqual:@"Hz"] && v >= 1000) s = [NSString stringWithFormat:@"%.3f kHz", v / 1000];
        else s = [NSString stringWithFormat:v >= 100 ? @"%.1f %@" : @"%.2f %@", v, says];
        put16(o, s, 128); return kResultOk;
      }
    }
    tresult PLUGIN_API getParamValueByString(Vst::ParamID id, Vst::TChar *t, Vst::ParamValue &o) override {
      if (!t) return kInvalidArgument;
      @autoreleasepool {
        NSUInteger n = 0; while (n < 127 && t[n]) n++;
        NSString *s = [NSString stringWithCharacters:(const unichar *)t length:n]; NSScanner *in = [NSScanner scannerWithString:s]; in.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]; double v; bool number = [in scanDouble:&v] && isfinite(v); NSString *rest = [[s substringFromIndex:in.scanLocation] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        if (id == WHEEL) { if (!number) return kResultFalse; o = unit(v / 4 + .5); return kResultOk; }
        if (id > 1 && id <= OWN) { o = [s caseInsensitiveCompare:@"On"] == NSOrderedSame || (number && v >= .5); return kResultOk; }
        Knob k; if (!knob(id, k)) return kInvalidArgument;
        if (!number) return kResultFalse;
        if (!k.unit[0]) { o = k.low < 0 ? norm_of(&k, v / 100 * fmax(fabs(k.low), fabs(k.high))) : unit(v / 100); return kResultOk; }
        if (!strcmp(k.unit, "ms") && [rest isEqual:@"s"]) v *= 1000;
        if (!strcmp(k.unit, "Hz") && [rest caseInsensitiveCompare:@"khz"] == NSOrderedSame) v *= 1000;
        o = norm_of(&k, fmax(k.low, fmin(k.high, v))); return kResultOk;
      }
    }
    Vst::ParamValue PLUGIN_API normalizedParamToPlain(Vst::ParamID id, Vst::ParamValue x) override { Knob k; return knob(id, k) ? plain_of(&k, x) : x; }
    Vst::ParamValue PLUGIN_API plainParamToNormalized(Vst::ParamID id, Vst::ParamValue v) override { Knob k; return knob(id, k) ? norm_of(&k, fmax(k.low, fmin(k.high, v))) : unit(v); }
    Vst::ParamValue PLUGIN_API getParamNormalized(Vst::ParamID id) override { if (id >= 1 && id <= OWN) return u.hand[id - 1]; Knob k; return knob(id, k) ? norm_of(&k, atomic_load(&k.value)) : 0; }
    // Only what is shown. The sound hears of it in process(), at its frame.
    tresult PLUGIN_API setParamNormalized(Vst::ParamID id, Vst::ParamValue x) override {
      Plug *p = u.p; if (!p) return kNotInitialized;
      if (id >= 1 && id <= OWN) { u.hand[id - 1] = unit(x); return kResultOk; }
      os_unfair_lock_lock(&p->table); Knob *k = sound_knob(p->shown, id); if (k) atomic_store(&k->value, (float)plain_of(k, x)); os_unfair_lock_unlock(&p->table);
      return k ? kResultOk : kInvalidArgument; // a knob of another sound: nothing moves
    }
    tresult PLUGIN_API setComponentHandler(Vst::IComponentHandler *h) override {
      if (h == u.handler) return kResultOk;
      if (u.handler) u.handler->release(); if (u.handler2) u.handler2->release(); u.handler2 = nullptr;
      u.handler = h; if (h) { h->addRef(); void *o = nullptr; if (h->queryInterface(Vst::IComponentHandler2_iid, &o) == kResultOk) u.handler2 = (Vst::IComponentHandler2 *)o; }
      return kResultOk;
    }
    IPlugView *PLUGIN_API createView(FIDString name) override { return u.p && name && !strcmp(name, Vst::ViewType::kEditor) ? new Pane(u.p) : nullptr; }
    tresult PLUGIN_API getMidiControllerAssignment(int32 bus, int16 channel, Vst::CtrlNumber c, Vst::ParamID &id) override { if (bus || channel < 0 || channel > 15) return kResultFalse; for (int h = 0; h < OWN; h++) if (HAND[h].midi == c) { id = h + 1; return kResultTrue; } return kResultFalse; }
  };

  _Atomic uint32 holders = 1; Hands hands{*this}; Plug *p = nullptr; _Atomic double hand[OWN];
  Vst::IComponentHandler *handler = nullptr; Vst::IComponentHandler2 *handler2 = nullptr; Phyzome3Link *link = nil;
  // the sound thread's own: where the host's song is, and where each knob was left at the end of the last slice
  struct { bool there, runs; double beat, bpm; } song{}; UInt32 heard_of = 0; float heard[KNOBS]; int turns = 0;

  static OSStatus beat(void *v, Float64 *b, Float64 *t) { auto &s = ((Unit *)v)->song; if (!s.there) return -1; if (b) *b = s.beat; if (t) *t = s.bpm; return noErr; }
  static OSStatus state(void *v, Boolean *r, Boolean *changed, Float64 *, Boolean *, Float64 *, Float64 *) { if (r) *r = ((Unit *)v)->song.runs; if (changed) *changed = false; return noErr; }
  void open_plug() {
    link = [Phyzome3Link new]; link->u = this; p = (Plug *)calloc(1, sizeof *p); p->me = (AudioComponentInstance)(void *)this; atomic_store(&p->holders, 1);
    p->play = p->table = p->notes = OS_UNFAIR_LOCK_INIT; p->rate = 44100; p->most = 1156; p->bpm = 120; p->hold = 1; p->range = 2; p->rpn = -1;
    size_t deep = SLICE * 3 + 4 * TAPS + ROW; p->l = (float *)calloc(SLICE, 4); p->r = (float *)calloc(SLICE, 4); p->el = (float *)calloc(deep, 4); p->er = (float *)calloc(deep, 4);
    p->host = HostCallbackInfo{this, beat, NULL, state, NULL}; for (int i = 0; i < OWN; i++) hand[i] = HAND[i].start; heard_of = 0;
  }
  void turn(UInt32 id, float v, double at) { if (turns++ < MOST_TURNS) play_queue(p, (Event){at, TURN, 0, v, id}); }
  // A knob as the host moves it: straight lines between its points, a step every 64 frames, and the engine slides between those.
  void follow(Vst::IParamValueQueue *q, Sound *s, int32 frames) {
    Knob *k = sound_knob(s, q->getParameterId()); if (!k) return; int i = (int)(k - s->knob), n = q->getPointCount(); double from = norm_of(k, heard[i]), grain = fmax(64, frames / 32), last = 0; float v = heard[i];
    for (int c = 0; c < n; c++) {
      int32 at; Vst::ParamValue to; if (q->getPoint(c, at, to) != kResultOk) continue; to = unit(to); at = MAX(0, MIN(at, MAX(0, frames - 1)));
      float end = plain_of(k, to);
      // While another sound waits for its turn, it takes the last place with it.
      if (s == p->next) atomic_store(&k->turned, true);
      else if (at <= last || end == v) turn(k->param, end, at);
      else for (double x = last; x < at; x += grain) { double y = fmin(at, x + grain); turn(k->param, y >= at ? end : (float)plain_of(k, from + (to - from) * (y - last) / (at - last)), x); }
      from = to; last = at; v = end;
    }
    if (n > 0) { heard[i] = v; atomic_store(&k->value, v); if (turns >= MOST_TURNS) atomic_store(&k->turned, true); }
  }
  void hand_moved(Vst::ParamID id, Vst::IParamValueQueue *q, int32 frames) {
    for (int c = 0, n = q->getPointCount(); c < n; c++) {
      int32 at; Vst::ParamValue x; if (q->getPoint(c, at, x) != kResultOk) continue; x = unit(x); hand[id - 1] = x; Event e = {(double)MAX(0, MIN(at, MAX(0, frames - 1)))}; if (turns++ >= MOST_TURNS && c < n - 1) continue;
      switch (id) {
        case WHEEL: { int w = (int)lround(x * 16383) - 8192; e.what = BEND; e.value = w * (float)p->range / (w > 0 ? 8191 : 8192); play_queue(p, e); break; } // two keys each way, in the steps a wheel has
        case PEDAL_: e.what = PEDAL; e.value = x >= .5; play_queue(p, e); break;
        case NOTES_OFF: e.what = OFF; play_queue(p, e); break;
        case SOUND_OFF: e.what = SILENCE; play_queue(p, e); break;
        case HANDS_OFF: e.what = PEDAL; play_queue(p, e); e.what = BEND; play_queue(p, e); break;
      }
    }
  }
public:
  Unit() { for (auto &h : hand) h = 0; }
  ~Unit() { terminate(); }
  tresult PLUGIN_API queryInterface(const TUID id, void **o) override {
#define GIVE(I, from) if (FUnknownPrivate::iidEqual(id, I##_iid)) { addRef(); *o = static_cast<I *>(from); return kResultOk; }
    using namespace Vst; if (!o) return kInvalidArgument;
    if (FUnknownPrivate::iidEqual(id, FUnknown_iid) || FUnknownPrivate::iidEqual(id, IPluginBase_iid)) { addRef(); *o = static_cast<IComponent *>(this); return kResultOk; }
    GIVE(IComponent, this) GIVE(IAudioProcessor, this) GIVE(IProcessContextRequirements, this) GIVE(IEditController, &hands) GIVE(IMidiMapping, &hands)
    *o = nullptr; return kNoInterface;
  }
  uint32 PLUGIN_API addRef() override { return ++holders; }
  uint32 PLUGIN_API release() override { uint32 n = --holders; if (!n) delete this; return n; }
  tresult PLUGIN_API initialize(FUnknown *) override {
    if (p) return kResultFalse;
    @autoreleasepool {
      NSArray<NSDictionary *> *all = phyzome_engine() ? phyzome_ready() : nil; if (!all.count) return kResultFalse;
      open_plug(); NSDictionary *r = all[0]; if (plug_take(p, @{@"preset": r[@"preset"], @"title": r[@"title"], @"gain": r[@"gain"], @"ready": r[@"id"]}, NULL)) return kResultOk;
      plug_drop(p); p = nullptr; return kResultFalse;
    }
  }
  tresult PLUGIN_API terminate() override {
    if (!p) return kResultFalse;
    link->u = nullptr; hands.setComponentHandler(nullptr); atomic_store(&p->closed, true); atomic_store(&p->ready, false); @autoreleasepool { plug_drop(p); } p = nullptr; return kResultOk; // a window that is still open keeps it a little longer
  }

  // ---- IComponent
  tresult PLUGIN_API getControllerClassId(TUID) override { return kResultFalse; } // there is no second object
  tresult PLUGIN_API setIoMode(Vst::IoMode) override { return kNotImplemented; }
  int32 PLUGIN_API getBusCount(Vst::MediaType t, Vst::BusDirection d) override { return (t == Vst::kAudio && d == Vst::kOutput) || (t == Vst::kEvent && d == Vst::kInput); }
  tresult PLUGIN_API getBusInfo(Vst::MediaType t, Vst::BusDirection d, int32 i, Vst::BusInfo &o) override {
    if (i || !getBusCount(t, d)) return kInvalidArgument;
    o.mediaType = t; o.direction = d; o.channelCount = t == Vst::kAudio ? 2 : 16; o.busType = Vst::kMain; o.flags = Vst::BusInfo::kDefaultActive; put16(o.name, t == Vst::kAudio ? @"Out" : @"Keys", 128); return kResultOk;
  }
  tresult PLUGIN_API getRoutingInfo(Vst::RoutingInfo &, Vst::RoutingInfo &) override { return kNotImplemented; }
  tresult PLUGIN_API activateBus(Vst::MediaType t, Vst::BusDirection d, int32 i, TBool) override { return i || !getBusCount(t, d) ? kInvalidArgument : kResultOk; }
  tresult PLUGIN_API setActive(TBool on) override {
    if (!p) return kNotInitialized;
    if (!!on == atomic_load(&p->ready)) return kResultOk; // it is already, as the kit's own base class answers
    if (on) { os_unfair_lock_lock(&p->play); play_begin(p); os_unfair_lock_unlock(&p->play); }
    atomic_store(&p->ready, (bool)on); return kResultOk;
  }
  // The whole sound goes into the host's project, so it opens again without any file: "PHYZOME1", then the length, then the text.
  tresult PLUGIN_API getState(IBStream *s) override {
    if (!p) return kNotInitialized;
    if (!s) return kInvalidArgument;
    @autoreleasepool {
      NSData *d = [NSJSONSerialization dataWithJSONObject:kept(p) options:NSJSONWritingSortedKeys error:nil]; if (!d) return kResultFalse;
      NSMutableData *o = [NSMutableData dataWithBytes:"PHYZOME1" length:8]; uint32_t n = CFSwapInt32HostToLittle((uint32_t)d.length); [o appendBytes:&n length:4]; [o appendData:d];
      for (int32 at = 0, got = 0; at < (int32)o.length; at += got) if (s->write((char *)o.mutableBytes + at, (int32)o.length - at, &got) != kResultOk || got <= 0) return kResultFalse;
      return kResultOk;
    }
  }
  tresult PLUGIN_API setState(IBStream *s) override {
    if (!p) return kNotInitialized;
    if (!s) return kInvalidArgument;
    @autoreleasepool {
      auto all = [&](void *to, int32 n) { for (int32 at = 0, got = 0; at < n; at += got) if (s->read((char *)to + at, n - at, &got) != kResultOk || got <= 0) return false; return true; };
      char head[12]; uint32_t n; if (!all(head, 12) || memcmp(head, "PHYZOME1", 8)) return kResultFalse;
      memcpy(&n, head + 8, 4); n = CFSwapInt32LittleToHost(n); if (!n || n > 1 << 20) return kResultFalse;
      NSMutableData *d = [NSMutableData dataWithLength:n]; if (!all(d.mutableBytes, n)) return kResultFalse;
      NSDictionary *o = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil]; if (![o isKindOfClass:NSDictionary.class]) return kResultFalse;
      if ([o isEqual:[NSJSONSerialization JSONObjectWithData:[NSJSONSerialization dataWithJSONObject:kept(p) options:0 error:nil] options:0 error:nil]]) return kResultOk; // it stands like that already
      if (!plug_take(p, o, NULL)) return kResultFalse;
      Phyzome3Link *l = link; dispatch_async(dispatch_get_main_queue(), ^{ if (l->u) l->u->renewed(false); });
      return kResultOk;
    }
  }

  // ---- IAudioProcessor
  tresult PLUGIN_API setBusArrangements(Vst::SpeakerArrangement *, int32 ins, Vst::SpeakerArrangement *outs, int32 n) override { return !ins && n == 1 && outs && outs[0] == Vst::SpeakerArr::kStereo ? kResultTrue : kResultFalse; }
  tresult PLUGIN_API getBusArrangement(Vst::BusDirection d, int32 i, Vst::SpeakerArrangement &a) override { if (d != Vst::kOutput || i) return kInvalidArgument; a = Vst::SpeakerArr::kStereo; return kResultOk; }
  tresult PLUGIN_API canProcessSampleSize(int32 s) override { return s == Vst::kSample32 || s == Vst::kSample64 ? kResultTrue : kResultFalse; } // 64 bits are the same numbers, written wider
  uint32 PLUGIN_API getLatencySamples() override { return !p || p->rate == 48000 ? 0 : (uint32)ceil(TAPS / 2 * p->rate / 48000); }
  uint32 PLUGIN_API getTailSamples() override { return p ? (uint32)(10 * p->rate) : 0; }
  tresult PLUGIN_API setupProcessing(Vst::ProcessSetup &s) override {
    if (!p) return kNotInitialized;
    if (atomic_load(&p->ready) || canProcessSampleSize(s.symbolicSampleSize) != kResultTrue || !(s.sampleRate >= 22050 && s.sampleRate <= 192000)) return kResultFalse;
    os_unfair_lock_lock(&p->play); p->rate = s.sampleRate; p->offline = s.processMode == Vst::kOffline; os_unfair_lock_unlock(&p->play); return kResultOk; // any length of slice is taken, and offline it is the same sound
  }
  tresult PLUGIN_API setProcessing(TBool on) override { if (!p) return kNotInitialized; if (on) { os_unfair_lock_lock(&p->play); play_reset(p); os_unfair_lock_unlock(&p->play); } return kResultOk; }
  uint32 PLUGIN_API getProcessContextRequirements() override { return kNeedProjectTimeMusic | kNeedTempo | kNeedTransportState; }
  tresult PLUGIN_API process(Vst::ProcessData &d) override {
    if (!p || !atomic_load(&p->ready)) return kNotInitialized;
    bool wide = d.symbolicSampleSize == Vst::kSample64; if (canProcessSampleSize(d.symbolicSampleSize) != kResultTrue || d.numSamples < 0) return kInvalidArgument;
    // Whoever else takes this lock holds it for a moment only, and gives way (it lends its holder this thread's place).
    os_unfair_lock_lock(&p->play); Sound *s = p->next ? p->next : p->now; turns = 0;
    if (s->number != heard_of) { heard_of = s->number; for (int i = 0; i < s->knobs; i++) heard[i] = atomic_load(&s->knob[i].value); }
    // Knobs, wheel and pedal before the keys of the same frame.
    if (d.inputParameterChanges) for (int32 i = 0, n = d.inputParameterChanges->getParameterCount(); i < n; i++) if (auto *q = d.inputParameterChanges->getParameterData(i)) { Vst::ParamID id = q->getParameterId(); if (id >= 1 && id <= OWN) hand_moved(id, q, d.numSamples); else follow(q, s, d.numSamples); }
    if (d.inputEvents) for (int32 i = 0, n = d.inputEvents->getEventCount(); i < n; i++) {
      Vst::Event v; if (d.inputEvents->getEvent(i, v) != kResultOk) continue; Event e = {(double)MAX(0, MIN(v.sampleOffset, MAX(0, d.numSamples - 1)))};
      if (v.type == Vst::Event::kNoteOnEvent) { e.what = DOWN; e.key = v.noteOn.pitch & 127; e.value = fmaxf(1, roundf((float)unit(v.noteOn.velocity) * 127)); play_queue(p, e); }
      else if (v.type == Vst::Event::kNoteOffEvent) { e.what = UP; e.key = v.noteOff.pitch & 127; play_queue(p, e); }
    }
    const Vst::ProcessContext *c = d.processContext; song = {};
    if (c) {
      bool fast = c->state & Vst::ProcessContext::kTempoValid; song.bpm = fast ? c->tempo : 0; song.runs = c->state & Vst::ProcessContext::kPlaying;
      if (c->state & Vst::ProcessContext::kProjectTimeMusicValid) { song.there = true; song.beat = c->projectTimeMusic; } else if (fast) { song.there = true; song.beat = c->projectTimeSamples / p->rate * c->tempo / 60; }
    }
    void *out[2] = {}; Vst::AudioBusBuffers *b = d.numOutputs > 0 ? d.outputs : nullptr; bool still = true;
    if (b && b->channelBuffers32) for (int ch = 0; ch < b->numChannels; ch++) { void *to = wide ? (void *)b->channelBuffers64[ch] : (void *)b->channelBuffers32[ch]; if (ch < 2) out[ch] = to; else if (to) memset(to, 0, d.numSamples * (wide ? 8 : 4)); }
    for (int32 at = 0; at < d.numSamples;) {
      int32 n = MIN(SLICE, d.numSamples - at); play_slice(p, n);
      for (int32 i = 0; still && i < n; i++) still = p->l[i] == 0 && p->r[i] == 0;
      const float *from[2] = {p->l, p->r};
      for (int ch = 0; ch < 2; ch++) if (out[ch]) { if (wide) for (int32 i = 0; i < n; i++) ((double *)out[ch])[at + i] = from[ch][i]; else memcpy((float *)out[ch] + at, from[ch], n * 4); }
      at += n; if (song.runs) song.beat += n * p->bpm / 60 / p->rate;
    }
    if (b) b->silenceFlags = still ? b->numChannels >= 64 ? ~0ull : (1ull << MAX(0, b->numChannels)) - 1 : 0;
    os_unfair_lock_unlock(&p->play); return kResultOk;
  }

  // ---- what the window tells
  void moves(const AudioUnitEvent *e) {
    if (!handler) return; UInt32 id = e->mArgument.mParameter.mParameterID; Knob k;
    if (e->mEventType == kAudioUnitEvent_BeginParameterChangeGesture) handler->beginEdit(id);
    else if (e->mEventType == kAudioUnitEvent_EndParameterChangeGesture) handler->endEdit(id);
    else if (e->mEventType == kAudioUnitEvent_ParameterValueChange && hands.knob(id, k)) handler->performEdit(id, norm_of(&k, atomic_load(&k.value)));
  }
  bool heeds() { return handler != nullptr; }
  void renewed(bool by_hand) { if (by_hand && handler2) handler2->setDirty(true); if (handler) handler->restartComponent(Vst::kParamTitlesChanged | Vst::kParamValuesChanged); } // another sound, other knobs
};

extern "C" {
OSStatus phyzome_tells(void *, void *, const AudioUnitEvent *e) { ((Unit *)(void *)e->mArgument.mParameter.mAudioUnit)->moves(e); return noErr; }
void unit_changed(Plug *p) { if (!atomic_load(&p->closed)) ((Unit *)(void *)p->me)->renewed(true); }
// The window turns a knob. A host that is playing brings it back at once in process(), and there it is heard; else it goes to the engine from here.
OSStatus unit_turn(Plug *p, AudioUnitParameterID id, float v, double at) {
  if (!isfinite(v)) return kAudioUnitErr_InvalidParameterValue;
  bool direct = atomic_load(&p->closed) || !((Unit *)(void *)p->me)->heeds() || !plays(p);
  os_unfair_lock_lock(&p->table); Knob *k = sound_knob(p->shown, id); if (k) { atomic_store(&k->value, fmaxf(k->low, fminf(k->high, v))); if (direct) atomic_store(&k->turned, true); } os_unfair_lock_unlock(&p->table);
  return k ? noErr : kAudioUnitErr_InvalidParameter;
}
}

// ---- the way in

class Factory final : public IPluginFactory3 {
public:
  tresult PLUGIN_API queryInterface(const TUID id, void **o) override { for (auto *i : {&FUnknown_iid, &IPluginFactory_iid, &IPluginFactory2_iid, &IPluginFactory3_iid}) if (FUnknownPrivate::iidEqual(id, *i)) { *o = static_cast<IPluginFactory3 *>(this); return kResultOk; } *o = nullptr; return kNoInterface; }
  uint32 PLUGIN_API addRef() override { return 1; } // it is there as long as the program
  uint32 PLUGIN_API release() override { return 1; }
  tresult PLUGIN_API getFactoryInfo(PFactoryInfo *o) override { if (!o) return kInvalidArgument; *o = PFactoryInfo("PHYZOME", "https://phyzome.com", "", PFactoryInfo::kUnicode); return kResultOk; }
  int32 PLUGIN_API countClasses() override { return 1; }
  tresult PLUGIN_API getClassInfo(int32 i, PClassInfo *o) override { if (i || !o) return kInvalidArgument; *o = PClassInfo(ID, PClassInfo::kManyInstances, kVstAudioEffectClass, "PHYZOME"); return kResultOk; }
  tresult PLUGIN_API getClassInfo2(int32 i, PClassInfo2 *o) override { if (i || !o) return kInvalidArgument; *o = PClassInfo2(ID, PClassInfo::kManyInstances, kVstAudioEffectClass, "PHYZOME", 0, Vst::PlugType::kInstrumentSynth, "PHYZOME", VERSION, kVstVersionString); return kResultOk; }
  tresult PLUGIN_API getClassInfoUnicode(int32 i, PClassInfoW *o) override { if (i || !o) return kInvalidArgument; *o = PClassInfoW(ID, PClassInfo::kManyInstances, kVstAudioEffectClass, STR16("PHYZOME"), 0, Vst::PlugType::kInstrumentSynth, STR16("PHYZOME"), STR16(VERSION), STR16("VST 3.8.1")); return kResultOk; }
  tresult PLUGIN_API setHostContext(FUnknown *) override { return kResultOk; }
  tresult PLUGIN_API createInstance(FIDString id, FIDString as, void **o) override {
    if (!id || !as || !o) return kInvalidArgument; *o = nullptr; if (!FUnknownPrivate::iidEqual(id, ID)) return kNoInterface;
    Unit *u = new Unit; tresult r = u->queryInterface(as, o); u->release(); return r;
  }
};
#define OUT extern "C" __attribute__((visibility("default")))
OUT bool bundleEntry(CFBundleRef) { return true; }
OUT bool bundleExit() { return true; }
OUT IPluginFactory *PLUGIN_API GetPluginFactory() { static Factory f; return &f; }
