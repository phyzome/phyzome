// What a host calls: an Audio Unit of version 2, an instrument without input and with one stereo output.
#import "plug.h"

#define GLOBAL if (scope != kAudioUnitScope_Global) return kAudioUnitErr_InvalidScope

void unit_heard(Plug *p, AudioUnitPropertyID id, AudioUnitScope s) { for (int i = 0; i < p->hears; i++) if (p->hear[i].id == id) p->hear[i].f(p->hear[i].u, p->me, id, s, 0); }
void unit_changed(Plug *p) {
  if (atomic_load(&p->closed)) return;
  unit_heard(p, kAudioUnitProperty_ParameterList, 0); unit_heard(p, kAudioUnitProperty_ParameterInfo, 0); unit_heard(p, kAudioUnitProperty_PresentPreset, 0);
  AudioUnitEvent e = {.mEventType = kAudioUnitEvent_PropertyChange}; e.mArgument.mProperty = (AudioUnitProperty){p->me, kAudioUnitProperty_ParameterList, kAudioUnitScope_Global, 0}; AUEventListenerNotify(NULL, NULL, &e);
}
static NSDictionary *ready_as(NSDictionary *r) { return @{@"preset": r[@"preset"], @"title": r[@"title"], @"gain": r[@"gain"], @"ready": r[@"id"]}; }

static OSStatus open_it(void *self, AudioComponentInstance me) {
  Plug *p = self; p->me = me; atomic_store(&p->holders, 1); AudioComponentGetDescription(AudioComponentInstanceGetComponent(me), &p->kind);
  p->play = p->table = p->notes = OS_UNFAIR_LOCK_INIT; p->rate = 44100; p->most = 1156; p->bpm = 120; p->hold = 1; p->range = 2; p->rpn = -1;
  size_t deep = SLICE * 3 + 4 * TAPS + ROW; p->l = calloc(SLICE, 4); p->r = calloc(SLICE, 4); p->el = calloc(deep, 4); p->er = calloc(deep, 4);
  @autoreleasepool { return phyzome_engine() && phyzome_ready().count && plug_take(p, ready_as(phyzome_ready()[0]), NULL) ? noErr : kAudioUnitErr_FailedInitialization; }
}
static OSStatus close_it(void *self) { Plug *p = self; atomic_store(&p->closed, true); atomic_store(&p->ready, false); p->hears = 0; plug_drop(p); return noErr; }
static OSStatus begin(void *self) { Plug *p = self; os_unfair_lock_lock(&p->play); play_begin(p); os_unfair_lock_unlock(&p->play); atomic_store(&p->ready, true); return noErr; }
static OSStatus end(void *self) { atomic_store(&((Plug *)self)->ready, false); return noErr; }
static OSStatus reset(void *self, AudioUnitScope scope, AudioUnitElement e) { Plug *p = self; os_unfair_lock_lock(&p->play); play_reset(p); os_unfair_lock_unlock(&p->play); return noErr; }

static AudioStreamBasicDescription form(Plug *p) { return (AudioStreamBasicDescription){p->rate, kAudioFormatLinearPCM, kAudioFormatFlagsNativeFloatPacked | kAudioFormatFlagIsNonInterleaved, 4, 1, 4, 2, 32, 0}; }
static bool rate_fits(double r) { return r >= 22050 && r <= 192000; }
static OSStatus info(void *self, AudioUnitPropertyID id, AudioUnitScope scope, AudioUnitElement e, UInt32 *size, Boolean *writes) {
  Plug *p = self; UInt32 n = 0; Boolean w = false;
  switch (id) {
    case kAudioUnitProperty_StreamFormat: case kAudioUnitProperty_SampleRate:
      if (scope != kAudioUnitScope_Output && scope != kAudioUnitScope_Global) return kAudioUnitErr_InvalidScope;
      if (e) return kAudioUnitErr_InvalidElement;
      n = id == kAudioUnitProperty_SampleRate ? 8 : sizeof(AudioStreamBasicDescription); w = true; break;
    case kAudioUnitProperty_ElementCount: n = 4; break;
    case kAudioUnitProperty_ParameterList: os_unfair_lock_lock(&p->table); n = scope ? 0 : p->shown->knobs * 4; os_unfair_lock_unlock(&p->table); break;
    case kAudioUnitProperty_ParameterInfo: { GLOBAL; os_unfair_lock_lock(&p->table); bool there = sound_knob(p->shown, e); os_unfair_lock_unlock(&p->table); if (!there) return kAudioUnitErr_InvalidParameter; n = sizeof(AudioUnitParameterInfo); break; }
    case kAudioUnitProperty_Latency: case kAudioUnitProperty_TailTime: GLOBAL; n = 8; break;
    case kAudioUnitProperty_MaximumFramesPerSlice: case kAudioUnitProperty_OfflineRender: GLOBAL; n = 4; w = true; break;
    case kAudioUnitProperty_LastRenderError: case kMusicDeviceProperty_InstrumentCount: GLOBAL; n = 4; break;
    case kAudioUnitProperty_ClassInfo: GLOBAL; n = sizeof(CFPropertyListRef); w = true; break;
    case kAudioUnitProperty_PresentPreset: GLOBAL; n = sizeof(AUPreset); w = true; break;
    case kAudioUnitProperty_FactoryPresets: GLOBAL; n = sizeof(CFArrayRef); break;
    case kAudioUnitProperty_SupportedNumChannels: GLOBAL; n = sizeof(AUChannelInfo); break;
    case kAudioUnitProperty_CocoaUI: GLOBAL; n = sizeof(AudioUnitCocoaViewInfo); break;
    case kAudioUnitProperty_HostCallbacks: GLOBAL; n = sizeof(HostCallbackInfo); w = true; break;
    case PLUG_POINTER: GLOBAL; n = sizeof(Plug *); break;
    default: return kAudioUnitErr_InvalidProperty;
  }
  if (size) *size = n;
  if (writes) *writes = w;
  return noErr;
}
static AudioUnitParameterUnit unit_of(const char *u) {
  return !strcmp(u, "Hz") ? kAudioUnitParameterUnit_Hertz : !strcmp(u, "ms") ? kAudioUnitParameterUnit_Milliseconds : !strcmp(u, "s") ? kAudioUnitParameterUnit_Seconds : !strcmp(u, "dB") ? kAudioUnitParameterUnit_Decibels : !strcmp(u, "%") ? kAudioUnitParameterUnit_Percent : kAudioUnitParameterUnit_Generic;
}
// The 29 as presets, for hosts that list them themselves. The list is the plugin's and stays: hosts do not own what is in it.
static CFArrayRef factory(void) {
  static CFMutableArrayRef all; static AUPreset each[64]; static dispatch_once_t once;
  dispatch_once(&once, ^{ all = CFArrayCreateMutable(NULL, 0, NULL); int i = 0; for (NSDictionary *r in phyzome_ready()) if (i < 64) { each[i] = (AUPreset){i, CFBridgingRetain(r[@"title"])}; CFArrayAppendValue(all, &each[i++]); } });
  return all;
}
static OSStatus get(void *self, AudioUnitPropertyID id, AudioUnitScope scope, AudioUnitElement e, void *d, UInt32 *size) {
  Plug *p = self; UInt32 n; OSStatus r = info(self, id, scope, e, &n, NULL); if (r) return r;
  if (!size) return kAudio_ParamError;
  if (!d) { *size = n; return noErr; }
  if (*size < n) return kAudioUnitErr_InvalidPropertyValue;
  *size = n;
  switch (id) {
    case kAudioUnitProperty_StreamFormat: *(AudioStreamBasicDescription *)d = form(p); break;
    case kAudioUnitProperty_SampleRate: *(Float64 *)d = p->rate; break;
    case kAudioUnitProperty_ElementCount: *(UInt32 *)d = scope == kAudioUnitScope_Global || scope == kAudioUnitScope_Output; break;
    case kAudioUnitProperty_ParameterList: os_unfair_lock_lock(&p->table); for (UInt32 i = 0; i < n / 4; i++) ((AudioUnitParameterID *)d)[i] = i < (UInt32)p->shown->knobs ? p->shown->knob[i].param : 0; os_unfair_lock_unlock(&p->table); break;
    case kAudioUnitProperty_ParameterInfo: {
      AudioUnitParameterInfo *i = d; memset(i, 0, sizeof *i); char name[64] = "", unit[16] = ""; bool logs = false;
      os_unfair_lock_lock(&p->table); Knob *k = sound_knob(p->shown, e); if (k) { text_into(name, 64, k->name); text_into(unit, 16, k->unit); logs = k->logs; i->minValue = k->low; i->maxValue = k->high; i->defaultValue = k->start; } os_unfair_lock_unlock(&p->table);
      if (!k) return kAudioUnitErr_InvalidParameter;
      text_into(i->name, sizeof i->name, name); i->cfNameString = CFStringCreateWithCString(NULL, name, kCFStringEncodingUTF8); i->unit = unit_of(unit);
      i->flags = kAudioUnitParameterFlag_IsReadable | kAudioUnitParameterFlag_IsWritable | (i->cfNameString ? kAudioUnitParameterFlag_HasCFNameString | kAudioUnitParameterFlag_CFNameRelease : 0) | (logs ? kAudioUnitParameterFlag_DisplayLogarithmic : 0); break; }
    case kAudioUnitProperty_Latency: *(Float64 *)d = p->rate == 48000 ? 0 : ceil(TAPS / 2 * p->rate / 48000) / p->rate; break;
    case kAudioUnitProperty_TailTime: *(Float64 *)d = 10; break;
    case kAudioUnitProperty_MaximumFramesPerSlice: *(UInt32 *)d = p->most; break;
    case kAudioUnitProperty_OfflineRender: *(UInt32 *)d = p->offline; break;
    case kAudioUnitProperty_LastRenderError: *(OSStatus *)d = p->last; p->last = 0; break;
    case kMusicDeviceProperty_InstrumentCount: *(UInt32 *)d = 0; break;
    case kAudioUnitProperty_PresentPreset: { os_unfair_lock_lock(&p->table); NSString *t = p->preset_name, *is = @(p->shown->ready); os_unfair_lock_unlock(&p->table); NSUInteger i = is.length ? [phyzome_ready() indexOfObjectPassingTest:^BOOL(NSDictionary *o, NSUInteger x, BOOL *s) { return [o[@"id"] isEqual:is]; }] : NSNotFound;
      *(AUPreset *)d = (AUPreset){i == NSNotFound ? -1 : (SInt32)i, CFBridgingRetain(t ?: @"Sound")}; break; }
    case kAudioUnitProperty_FactoryPresets: *(CFArrayRef *)d = CFRetain(factory()); break;
    case kAudioUnitProperty_SupportedNumChannels: *(AUChannelInfo *)d = (AUChannelInfo){0, 2}; break;
    case kAudioUnitProperty_CocoaUI: { AudioUnitCocoaViewInfo *v = d; v->mCocoaAUViewBundleLocation = CFBridgingRetain(phyzome_bundle().bundleURL); v->mCocoaAUViewClass[0] = CFSTR("PhyzomeUnitWindow"); break; }
    case kAudioUnitProperty_HostCallbacks: *(HostCallbackInfo *)d = p->host; break;
    case PLUG_POINTER: *(Plug **)d = p; break;
    case kAudioUnitProperty_ClassInfo: { // the whole sound goes into the host's project, so it opens again without any file
      os_unfair_lock_lock(&p->table); NSDictionary *s = sound_kept(p->shown); NSString *t = p->preset_name; os_unfair_lock_unlock(&p->table);
      *(CFPropertyListRef *)d = CFBridgingRetain(@{@kAUPresetVersionKey: @0, @kAUPresetTypeKey: @(p->kind.componentType), @kAUPresetSubtypeKey: @(p->kind.componentSubType), @kAUPresetManufacturerKey: @(p->kind.componentManufacturer), @kAUPresetNameKey: t ?: @"Sound", @"phyzome-form": @1, @"phyzome-sound": s}); break; }
  }
  return noErr;
}
static OSStatus set(void *self, AudioUnitPropertyID id, AudioUnitScope scope, AudioUnitElement e, const void *d, UInt32 size) {
  Plug *p = self; UInt32 n; Boolean w;
  if (id == kAudioUnitProperty_HostCallbacks) { // older hosts know fewer of them
    GLOBAL; HostCallbackInfo h = {0}; if (d) memcpy(&h, d, MIN(size, sizeof h));
    os_unfair_lock_lock(&p->play); p->host = h; os_unfair_lock_unlock(&p->play); return noErr;
  }
  OSStatus r = info(self, id, scope, e, &n, &w); if (r) return r;
  if (!w) return kAudioUnitErr_PropertyNotWritable;
  if (!d || size < n) return kAudioUnitErr_InvalidPropertyValue;
  bool ready = atomic_load(&p->ready);
  switch (id) {
    case kAudioUnitProperty_StreamFormat: {
      const AudioStreamBasicDescription *f = d; if (ready) return kAudioUnitErr_Initialized;
      if (f->mFormatID != kAudioFormatLinearPCM || !(f->mFormatFlags & kAudioFormatFlagIsFloat) || !(f->mFormatFlags & kAudioFormatFlagIsNonInterleaved) || f->mBitsPerChannel != 32 || f->mChannelsPerFrame != 2 || !rate_fits(f->mSampleRate)) return kAudioUnitErr_FormatNotSupported;
      if (p->rate != f->mSampleRate) { p->rate = f->mSampleRate; unit_heard(p, kAudioUnitProperty_SampleRate, kAudioUnitScope_Output); unit_heard(p, kAudioUnitProperty_Latency, 0); } break; }
    case kAudioUnitProperty_SampleRate: { double x = *(const Float64 *)d; if (ready) return kAudioUnitErr_Initialized; if (!rate_fits(x)) return kAudioUnitErr_FormatNotSupported; if (p->rate != x) { p->rate = x; unit_heard(p, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Output); unit_heard(p, kAudioUnitProperty_Latency, 0); } break; }
    case kAudioUnitProperty_MaximumFramesPerSlice: { UInt32 m = *(const UInt32 *)d; if (ready) return kAudioUnitErr_Initialized; if (!m || m > SLICE) return kAudioUnitErr_InvalidPropertyValue; p->most = m; break; }
    case kAudioUnitProperty_OfflineRender: p->offline = *(const UInt32 *)d != 0; break; // it is the same either way
    case kAudioUnitProperty_PresentPreset: {
      const AUPreset *a = d; NSArray *all = phyzome_ready();
      if (a->presetNumber >= 0) { if (a->presetNumber >= (SInt32)all.count || !plug_take(p, ready_as(all[a->presetNumber]), NULL)) return kAudioUnitErr_InvalidPropertyValue; unit_changed(p); return noErr; }
      if (!a->presetName) return kAudioUnitErr_InvalidPropertyValue;
      os_unfair_lock_lock(&p->table); p->preset_name = [(__bridge NSString *)a->presetName copy]; os_unfair_lock_unlock(&p->table); break; }
    case kAudioUnitProperty_ClassInfo: {
      NSDictionary *o = (__bridge NSDictionary *)(*(const CFPropertyListRef *)d); if (![o isKindOfClass:NSDictionary.class]) return kAudioUnitErr_InvalidPropertyValue;
      NSDictionary *s = o[@"phyzome-sound"]; NSNumber *type = o[@kAUPresetSubtypeKey];
      if (![s isKindOfClass:NSDictionary.class] || ![type isKindOfClass:NSNumber.class] || [type unsignedIntValue] != p->kind.componentSubType || !plug_take(p, s, NULL)) return kAudioUnitErr_InvalidPropertyValue;
      if ([o[@kAUPresetNameKey] isKindOfClass:NSString.class]) { os_unfair_lock_lock(&p->table); p->preset_name = [o[@kAUPresetNameKey] copy]; os_unfair_lock_unlock(&p->table); }
      unit_changed(p); break; }
  }
  unit_heard(p, id, scope); return noErr;
}
static OSStatus add_hear(void *self, AudioUnitPropertyID id, AudioUnitPropertyListenerProc f, void *u) { Plug *p = self; if (p->hears == 64) return kAudio_MemFullError; p->hear[p->hears++] = (Hear){id, f, u}; return noErr; }
static OSStatus drop_hear(void *self, AudioUnitPropertyID id, AudioUnitPropertyListenerProc f) { Plug *p = self; for (int i = p->hears; i-- > 0;) if (p->hear[i].id == id && p->hear[i].f == f) p->hear[i] = p->hear[--p->hears]; return noErr; }
static OSStatus drop_hear_with(void *self, AudioUnitPropertyID id, AudioUnitPropertyListenerProc f, void *u) { Plug *p = self; for (int i = p->hears; i-- > 0;) if (p->hear[i].id == id && p->hear[i].f == f && p->hear[i].u == u) p->hear[i] = p->hear[--p->hears]; return noErr; }
static OSStatus add_tell(void *self, AURenderCallback f, void *u) { Plug *p = self; OSStatus r = noErr; os_unfair_lock_lock(&p->play); if (p->tells == 16) r = kAudio_MemFullError; else p->tell[p->tells++] = (Tell){f, u}; os_unfair_lock_unlock(&p->play); return r; }
static OSStatus drop_tell(void *self, AURenderCallback f, void *u) { Plug *p = self; os_unfair_lock_lock(&p->play); for (int i = p->tells; i-- > 0;) if (p->tell[i].f == f && p->tell[i].u == u) p->tell[i] = p->tell[--p->tells]; os_unfair_lock_unlock(&p->play); return noErr; }

static OSStatus get_knob(void *self, AudioUnitParameterID id, AudioUnitScope scope, AudioUnitElement e, Float32 *v) {
  Plug *p = self; GLOBAL; if (e) return kAudioUnitErr_InvalidElement;
  if (!v) return kAudio_ParamError;
  os_unfair_lock_lock(&p->table); Knob *k = sound_knob(p->shown, id); if (k) *v = atomic_load(&k->value); os_unfair_lock_unlock(&p->table);
  return k ? noErr : kAudioUnitErr_InvalidParameter;
}
OSStatus unit_turn(Plug *p, AudioUnitParameterID id, float v, double at) {
  if (!isfinite(v)) return kAudioUnitErr_InvalidParameterValue;
  os_unfair_lock_lock(&p->table); Knob *k = sound_knob(p->shown, id); if (k) { v = fmaxf(k->low, fminf(k->high, v)); atomic_store(&k->value, v); if (at <= 0) atomic_store(&k->turned, true); } os_unfair_lock_unlock(&p->table);
  if (!k) return kAudioUnitErr_InvalidParameter; // a knob of another sound: nothing moves
  if (at > 0) play_queue(p, (Event){at, TURN, 0, v, id});
  return noErr;
}
static OSStatus set_knob(void *self, AudioUnitParameterID id, AudioUnitScope scope, AudioUnitElement e, Float32 v, UInt32 at) { GLOBAL; if (e) return kAudioUnitErr_InvalidElement; return unit_turn(self, id, v, at); }
static OSStatus plan_knobs(void *self, const AudioUnitParameterEvent *e, UInt32 n) {
  for (UInt32 i = 0; i < n; i++) {
    AudioUnitScope scope = e[i].scope; GLOBAL; OSStatus r = noErr;
    if (e[i].eventType == kParameterEvent_Immediate) r = unit_turn(self, e[i].parameter, e[i].eventValues.immediate.value, e[i].eventValues.immediate.bufferOffset);
    else { // a slope: a step every 64 frames, and the engine slides between them
      double from = e[i].eventValues.ramp.startValue, to = e[i].eventValues.ramp.endValue, start = e[i].eventValues.ramp.startBufferOffset, len = e[i].eventValues.ramp.durationInFrames;
      for (double x = 0; !r && x < len; x += 64) { double y = fmin(len, x + 64); if (start + y > 0) r = unit_turn(self, e[i].parameter, from + (to - from) * y / len, fmax(1, start + x)); }
    }
    if (r) return r;
  }
  return noErr;
}
static OSStatus midi(void *self, UInt32 status, UInt32 a, UInt32 b, UInt32 at) {
  Plug *p = self; if (!atomic_load(&p->ready)) return kAudioUnitErr_Uninitialized;
  a &= 127; b &= 127; Event e = {.at = at};
  switch (status & 0xf0) {
    case 0x90: if (b) { e.what = DOWN; e.key = a; e.value = b; play_queue(p, e); break; } // fall through: strength 0 is up
    case 0x80: e.what = UP; e.key = a; play_queue(p, e); break;
    case 0xe0: { int x = (int)(b << 7 | a) - 8192; e.what = BEND; e.value = x * (float)p->range / (x > 0 ? 8191 : 8192); play_queue(p, e); break; }
    case 0xb0:
      if (a == 64) { e.what = PEDAL; e.value = b >= 64; play_queue(p, e); }
      else if (a == 123) { e.what = OFF; play_queue(p, e); }
      else if (a == 120) { e.what = SILENCE; play_queue(p, e); }
      else if (a == 121) { e.what = PEDAL; play_queue(p, e); e.what = BEND; play_queue(p, e); }
      // How far the wheel goes, if somebody says so (registered number 0); else two keys each way.
      else if (a == 101) p->rpn = b << 7 | (p->rpn & 127); else if (a == 100) p->rpn = (p->rpn & ~127) | b;
      else if (a == 6 && p->rpn == 0 && b >= 1 && b <= 48) p->range = b;
      break;
  }
  return noErr;
}
static OSStatus note_on(void *self, MusicDeviceInstrumentID i, MusicDeviceGroupID g, NoteInstanceID *id, UInt32 at, const MusicDeviceNoteParams *n) { if (!n) return kAudio_ParamError; UInt32 k = (UInt32)fmaxf(0, fminf(127, roundf(n->mPitch))); if (id) *id = k; return midi(self, 0x90, k, (UInt32)fmaxf(1, fminf(127, n->mVelocity)), at); }
static OSStatus note_off(void *self, MusicDeviceGroupID g, NoteInstanceID id, UInt32 at) { return midi(self, 0x80, id, 0, at); }

static OSStatus render(void *self, AudioUnitRenderActionFlags *f, const AudioTimeStamp *t, UInt32 bus, UInt32 n, AudioBufferList *io) {
  Plug *p = self;
  if (!atomic_load(&p->ready)) return p->last = kAudioUnitErr_Uninitialized;
  if (bus) return p->last = kAudioUnitErr_InvalidElement;
  if (n > p->most) return p->last = kAudioUnitErr_TooManyFramesToProcess;
  if (!io || io->mNumberBuffers != 2) return p->last = kAudioUnitErr_FormatNotSupported;
  for (int c = 0; c < 2; c++) if (io->mBuffers[c].mData && io->mBuffers[c].mDataByteSize < n * 4) return p->last = kAudio_ParamError; // nothing is written past its end
  AudioUnitRenderActionFlags pre = (f ? *f : 0) | kAudioUnitRenderAction_PreRender, post = (f ? *f : 0) | kAudioUnitRenderAction_PostRender; Tell tell[16];
  // Whoever else takes this lock holds it for a moment only, and gives way (it lends its holder this thread's place).
  os_unfair_lock_lock(&p->play); int tells = p->tells; memcpy(tell, p->tell, sizeof tell); os_unfair_lock_unlock(&p->play);
  for (int i = 0; i < tells; i++) tell[i].f(tell[i].u, &pre, t, bus, n, io);
  os_unfair_lock_lock(&p->play); if (n) play_slice(p, n);
  float *w[2] = {p->l, p->r}; for (int c = 0; c < 2; c++) { io->mBuffers[c].mDataByteSize = n * 4; io->mBuffers[c].mNumberChannels = 1; if (!io->mBuffers[c].mData) io->mBuffers[c].mData = w[c]; else memcpy(io->mBuffers[c].mData, w[c], n * 4); }
  os_unfair_lock_unlock(&p->play);
  for (int i = 0; i < tells; i++) tell[i].f(tell[i].u, &post, t, bus, n, io);
  return noErr;
}
#define SAY(which, f) case which: return (AudioComponentMethod)f
static AudioComponentMethod look(SInt16 which) {
  switch (which) {
    SAY(kAudioUnitInitializeSelect, begin); SAY(kAudioUnitUninitializeSelect, end); SAY(kAudioUnitResetSelect, reset); SAY(kAudioUnitRenderSelect, render);
    SAY(kAudioUnitGetPropertyInfoSelect, info); SAY(kAudioUnitGetPropertySelect, get); SAY(kAudioUnitSetPropertySelect, set);
    SAY(kAudioUnitAddPropertyListenerSelect, add_hear); SAY(kAudioUnitRemovePropertyListenerSelect, drop_hear); SAY(kAudioUnitRemovePropertyListenerWithUserDataSelect, drop_hear_with);
    SAY(kAudioUnitAddRenderNotifySelect, add_tell); SAY(kAudioUnitRemoveRenderNotifySelect, drop_tell);
    SAY(kAudioUnitGetParameterSelect, get_knob); SAY(kAudioUnitSetParameterSelect, set_knob); SAY(kAudioUnitScheduleParametersSelect, plan_knobs);
    SAY(kMusicDeviceMIDIEventSelect, midi); SAY(kMusicDeviceStartNoteSelect, note_on); SAY(kMusicDeviceStopNoteSelect, note_off);
  }
  return NULL;
}
__attribute__((visibility("default"))) void *PhyzomeUnit(const AudioComponentDescription *d) { Plug *p = calloc(1, sizeof *p); p->face.Open = open_it; p->face.Close = close_it; p->face.Lookup = look; return p; }
