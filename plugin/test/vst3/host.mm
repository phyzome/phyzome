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
#include "pluginterfaces/vst/vstspeaker.h"
#include <algorithm>
#include <map>
#include <mutex>
#include <vector>
#import <objc/runtime.h>
#import "v.h"
using namespace Steinberg; using namespace Steinberg::Vst;
#define NOBODY tresult PLUGIN_API queryInterface(const TUID, void **o) override { *o = nullptr; return kNoInterface; } uint32 PLUGIN_API addRef() override { return 1; } uint32 PLUGIN_API release() override { return 1; }
struct Keys final : IEventList { std::vector<Event> all; NOBODY int32 PLUGIN_API getEventCount() override { return (int32)all.size(); } tresult PLUGIN_API getEvent(int32 i, Event &e) override { if (i < 0 || i >= (int32)all.size()) return kResultFalse; e = all[i]; return kResultOk; } tresult PLUGIN_API addEvent(Event &e) override { all.push_back(e); return kResultOk; } };
struct Queue final : IParamValueQueue { ParamID id; std::vector<std::pair<int32, double>> all; NOBODY ParamID PLUGIN_API getParameterId() override { return id; } int32 PLUGIN_API getPointCount() override { return (int32)all.size(); } tresult PLUGIN_API getPoint(int32 i, int32 &at, ParamValue &v) override { if (i < 0 || i >= (int32)all.size()) return kResultFalse; at = all[i].first; v = all[i].second; return kResultOk; } tresult PLUGIN_API addPoint(int32, ParamValue, int32 &) override { return kNotImplemented; } };
struct Moves final : IParameterChanges { std::vector<Queue> all; NOBODY int32 PLUGIN_API getParameterCount() override { return (int32)all.size(); } IParamValueQueue *PLUGIN_API getParameterData(int32 i) override { return i < 0 || i >= (int32)all.size() ? nullptr : &all[i]; } IParamValueQueue *PLUGIN_API addParameterData(const ParamID &, int32 &) override { return nullptr; }
  void add(ParamID id, int32 at, double v) { for (auto &q : all) if (q.id == id) { q.all.push_back({at, v}); return; } Queue q; q.id = id; q.all.push_back({at, v}); all.push_back(q); } };
struct Tape final : IBStream { std::vector<char> d; int64 at = 0; NOBODY tresult PLUGIN_API read(void *to, int32 n, int32 *got) override { n = (int32)std::max<int64>(0, std::min<int64>(std::min(n, 1000), (int64)d.size() - at)); memcpy(to, d.data() + at, n); at += n; if (got) *got = n; return kResultOk; } // a thousand at a time, as a host may
  tresult PLUGIN_API write(void *from, int32 n, int32 *got) override { n = std::min(n, 1000); d.resize(std::max<size_t>(d.size(), at + n)); memcpy(d.data() + at, from, n); at += n; if (got) *got = n; return kResultOk; } tresult PLUGIN_API seek(int64 p, int32 m, int64 *r) override { at = m == kIBSeekSet ? p : m == kIBSeekCur ? at + p : (int64)d.size() + p; if (r) *r = at; return kResultOk; } tresult PLUGIN_API tell(int64 *p) override { *p = at; return kResultOk; } };
struct One final : IComponentHandler, IComponentHandler2 { // one instance, and what a host keeps for it
  IComponent *c = nullptr; IAudioProcessor *a = nullptr; IEditController *e = nullptr; IMidiMapping *m = nullptr; Keys keys, keys2; Moves moves, moves2; std::mutex lock; VTold told{0, 0, 0, 0, 0, 0, true}; ParamID held = 0; int refs = 1; std::vector<double> dl, dr;
  tresult PLUGIN_API queryInterface(const TUID id, void **o) override { if (FUnknownPrivate::iidEqual(id, IComponentHandler2_iid)) { *o = static_cast<IComponentHandler2 *>(this); addRef(); return kResultOk; } if (FUnknownPrivate::iidEqual(id, IComponentHandler_iid) || FUnknownPrivate::iidEqual(id, FUnknown_iid)) { *o = static_cast<IComponentHandler *>(this); addRef(); return kResultOk; } *o = nullptr; return kNoInterface; }
  uint32 PLUGIN_API addRef() override { return ++refs; } uint32 PLUGIN_API release() override { return --refs; }
  tresult PLUGIN_API beginEdit(ParamID id) override { told.begins++; if (held) told.order = false; held = id; return kResultOk; }
  tresult PLUGIN_API performEdit(ParamID id, ParamValue v) override { told.performs++; if (held != id) told.order = false; std::lock_guard<std::mutex> g(lock); moves.add(id, 0, v); return kResultOk; }
  tresult PLUGIN_API endEdit(ParamID id) override { told.ends++; if (held != id) told.order = false; held = 0; return kResultOk; }
  tresult PLUGIN_API restartComponent(int32 f) override { told.restarts++; told.flags |= f; return kResultOk; }
  tresult PLUGIN_API setDirty(TBool) override { told.dirty++; return kResultOk; } tresult PLUGIN_API requestOpenEditor(FIDString) override { return kNotImplemented; } tresult PLUGIN_API startGroupEdit() override { return kNotImplemented; } tresult PLUGIN_API finishGroupEdit() override { return kNotImplemented; }
};
static IPluginFactory *factory; static TUID which;
#define O ((One *)h->v)
bool v_load(NSString *path) {
  CFBundleRef b = CFBundleCreate(NULL, (__bridge CFURLRef)[NSURL fileURLWithPath:path]); if (!b || !CFBundleLoadExecutable(b)) return false;
  auto in = (bool (*)(CFBundleRef))CFBundleGetFunctionPointerForName(b, CFSTR("bundleEntry")); auto f = (IPluginFactory * (*)())CFBundleGetFunctionPointerForName(b, CFSTR("GetPluginFactory")); if (!in || !f || !in(b)) return false;
  factory = f(); PClassInfo i; if (!factory || factory->countClasses() != 1 || factory->getClassInfo(0, &i) != kResultOk) return false; memcpy(which, i.cid, sizeof which); return true;
}
bool v_start(VHost *h, double rate, uint32_t slice) {
  *h = VHost{}; h->bpm = 120; One *o = new One; h->v = o; if (factory->createInstance(which, IComponent_iid, (void **)&o->c) != kResultOk || o->c->initialize(static_cast<IComponentHandler *>(o)) != kResultOk) return false;
  if (o->c->queryInterface(IAudioProcessor_iid, (void **)&o->a) || o->c->queryInterface(IEditController_iid, (void **)&o->e) || o->e->queryInterface(IMidiMapping_iid, (void **)&o->m) || o->e->setComponentHandler(o)) return false;
  SpeakerArrangement s = SpeakerArr::kStereo; if (o->a->setBusArrangements(nullptr, 0, &s, 1) != kResultTrue) return false; o->c->activateBus(kAudio, kOutput, 0, true); o->c->activateBus(kEvent, kInput, 0, true); return v_rate(h, rate, slice);
}
bool v_rate(VHost *h, double rate, uint32_t slice) {
  One *o = O; o->a->setProcessing(false); o->c->setActive(false); ProcessSetup s{kRealtime, h->wide ? kSample64 : kSample32, (int32)slice, rate}; if (o->a->setupProcessing(s) != kResultOk || o->c->setActive(true) != kResultOk) return false; o->a->setProcessing(true); h->rate = rate; h->slice = slice; return true;
}
void v_stop(VHost *h) { One *o = O; o->a->setProcessing(false); o->c->setActive(false); o->e->setComponentHandler(nullptr); o->c->terminate(); o->m->release(); o->e->release(); o->a->release(); uint32 left = o->c->release(); if (left) printf("BAD  an instance was not let go: %u\n", left); if (o->refs != 1) printf("BAD  the plugin still holds its host: %d\n", o->refs); delete o; h->v = NULL; }
void v_reset(VHost *h) { O->a->setProcessing(false); O->a->setProcessing(true); }
void (*v_around)(bool) = nullptr;
void v_slice(VHost *h, uint32_t n, float *l, float *r) {
  One *o = O; { std::lock_guard<std::mutex> g(o->lock); std::swap(o->keys.all, o->keys2.all); std::swap(o->moves.all, o->moves2.all); o->keys.all.clear(); o->moves.all.clear(); }
  for (auto &q : o->moves2.all) std::stable_sort(q.all.begin(), q.all.end(), [](auto &a, auto &b) { return a.first < b.first; });
  ProcessContext c{}; c.sampleRate = h->rate; c.projectTimeSamples = (TSamples)h->at; c.state = ProcessContext::kProjectTimeMusicValid | ProcessContext::kTempoValid | (h->plays ? ProcessContext::kPlaying : 0); c.projectTimeMusic = h->beat; c.tempo = h->bpm;
  float *ch[2] = {l, r}; double *wide[2]; AudioBusBuffers b; b.numChannels = 2; b.silenceFlags = 0; if (h->wide) { o->dl.resize(n); o->dr.resize(n); wide[0] = o->dl.data(); wide[1] = o->dr.data(); b.channelBuffers64 = wide; } else b.channelBuffers32 = ch;
  ProcessData d; d.processMode = kRealtime; d.symbolicSampleSize = h->wide ? kSample64 : kSample32; d.numSamples = (int32)n; d.numOutputs = n ? 1 : 0; d.outputs = n ? &b : nullptr; d.inputParameterChanges = &o->moves2; d.inputEvents = &o->keys2; d.processContext = &c;
  if (v_around) v_around(true); tresult e = o->a->process(d); if (v_around) v_around(false); if (e != kResultOk) h->e = e; if (h->wide) for (uint32_t i = 0; i < n; i++) { l[i] = o->dl[i]; r[i] = o->dr[i]; } h->silent = b.silenceFlags == 3;
}
void v_note(VHost *h, bool down, int key, double v, uint32_t at) { Event e{}; e.sampleOffset = at; e.type = down ? Event::kNoteOnEvent : Event::kNoteOffEvent; if (down) { e.noteOn.pitch = key; e.noteOn.velocity = v; e.noteOn.noteId = -1; } else { e.noteOff.pitch = key; e.noteOff.noteId = -1; } std::lock_guard<std::mutex> g(O->lock); O->keys.all.push_back(e); }
void v_midi(VHost *h, int s, int a, int b, uint32_t at) {
  if ((s & 0xf0) == 0x90 && b) { v_note(h, true, a, b / 127.f, at); return; } if ((s & 0xf0) == 0x80 || (s & 0xf0) == 0x90) { v_note(h, false, a, 0, at); return; }
  CtrlNumber c = (s & 0xf0) == 0xe0 ? kPitchBend : a; double v = c == kPitchBend ? (b << 7 | a) / 16383. : b / 127.; ParamID id; if (O->m->getMidiControllerAssignment(0, s & 15, c, id) != kResultTrue) return; std::lock_guard<std::mutex> g(O->lock); O->moves.add(id, at, v);
}
int v_params(VHost *h, VPar *out) { int n = 0; for (int32 i = 0, c = O->e->getParameterCount(); i < c && n < 128; i++) { ParameterInfo p; if (O->e->getParameterInfo(i, p) != kResultOk || p.id <= 5) continue; VPar &q = out[n++]; q.id = p.id; q.flags = p.flags; q.low = O->e->normalizedParamToPlain(p.id, 0); q.high = O->e->normalizedParamToPlain(p.id, 1); q.start = O->e->normalizedParamToPlain(p.id, p.defaultNormalizedValue); @autoreleasepool { strlcpy(q.name, [NSString stringWithFormat:@"%S", (const unichar *)p.title].UTF8String, sizeof q.name); } } return n; }
static bool there(VHost *h, uint32_t id) { for (int32 i = 0, c = O->e->getParameterCount(); i < c; i++) { ParameterInfo p; if (O->e->getParameterInfo(i, p) == kResultOk && p.id == id) return true; } return false; }
float v_value(VHost *h, uint32_t id) { return there(h, id) ? O->e->normalizedParamToPlain(id, O->e->getParamNormalized(id)) : NAN; }
int v_only_show(VHost *h, uint32_t id, double v) { return O->e->setParamNormalized(id, O->e->plainParamToNormalized(id, v)); }
int v_turn(VHost *h, uint32_t id, double v) { double n = O->e->plainParamToNormalized(id, v); int e = O->e->setParamNormalized(id, n); std::lock_guard<std::mutex> g(O->lock); O->moves.add(id, 0, n); return e; }
void v_point(VHost *h, uint32_t id, double v, uint32_t at) { double n = O->e->plainParamToNormalized(id, v); std::lock_guard<std::mutex> g(O->lock); O->moves.add(id, at, n); }
double v_there_and_back(VHost *h, uint32_t id, double v) { return O->e->normalizedParamToPlain(id, O->e->plainParamToNormalized(id, v)); }
bool v_text_back(VHost *h, uint32_t id, double n, double *back, char *text) { String128 s; if (O->e->getParamStringByValue(id, n, s) != kResultOk) return false; @autoreleasepool { strlcpy(text, [NSString stringWithFormat:@"%S", (const unichar *)s].UTF8String, 128); } return O->e->getParamValueByString(id, s, *back) == kResultOk; }
NSData *v_state(VHost *h) { Tape t; return O->c->getState(&t) == kResultOk ? [NSData dataWithBytes:t.d.data() length:t.d.size()] : nil; }
bool v_restore(VHost *h, NSData *d) { Tape t; t.d.assign((const char *)d.bytes, (const char *)d.bytes + d.length); bool ok = O->c->setState(&t) == kResultOk; t.at = 0; O->e->setComponentState(&t); return ok; }
uint32_t v_latency(VHost *h) { return O->a->getLatencySamples(); }
NSView *v_window(VHost *h) {
  IPlugView *w = O->e->createView("editor"); ViewRect r; if (!w || w->isPlatformTypeSupported(kPlatformTypeNSView) != kResultTrue || w->getSize(&r) != kResultOk) return nil;
  NSWindow *win = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, r.getWidth(), r.getHeight()) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO]; win.releasedWhenClosed = NO; if (w->attached((__bridge void *)win.contentView, kPlatformTypeNSView) != kResultOk) return nil;
  NSView *v = win.contentView.subviews.lastObject; objc_setAssociatedObject(v, "w", win, OBJC_ASSOCIATION_RETAIN); objc_setAssociatedObject(win.contentView, "v", [NSValue valueWithPointer:w], OBJC_ASSOCIATION_RETAIN); return v;
}
bool v_shut(NSView *v) { NSView *in = v.superview; IPlugView *w = (IPlugView *)[objc_getAssociatedObject(in, "v") pointerValue]; bool ok = w->removed() == kResultOk && !in.subviews.count; objc_setAssociatedObject(v, "w", nil, OBJC_ASSOCIATION_RETAIN); return w->release() == 0 && ok; }
VTold v_told(VHost *h) { return O->told; }
void v_deaf(VHost *h) { O->e->setComponentHandler(nullptr); }
