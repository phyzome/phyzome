// Opens sounds, knows their knobs, keeps them in a project.
#import "plug.h"
#include <dlfcn.h>

struct Engine E;
NSBundle *phyzome_bundle(void) {
  static NSBundle *b; static dispatch_once_t once;
  dispatch_once(&once, ^{ Dl_info i; dladdr((void *)phyzome_bundle, &i); NSString *p = @(i.dli_fname); for (int k = 0; k < 3; k++) p = p.stringByDeletingLastPathComponent; b = [NSBundle bundleWithPath:p]; });
  return b;
}
bool phyzome_engine(void) {
  static bool ok; static dispatch_once_t once;
  dispatch_once(&once, ^{
    void *d = dlopen([phyzome_bundle().privateFrameworksPath stringByAppendingPathComponent:@"engine.dylib"].fileSystemRepresentation, RTLD_NOW | RTLD_LOCAL);
    if (!d) { NSLog(@"PHYZOME: %s", dlerror()); return; }
    void **to[] = {(void **)&E.open, (void **)&E.close, (void **)&E.try_it, (void **)&E.play, (void **)&E.press, (void **)&E.release, (void **)&E.pedal, (void **)&E.let_go, (void **)&E.bend, (void **)&E.turn, (void **)&E.stand, (void **)&E.seek, (void **)&E.hush, (void **)&E.tempo, (void **)&E.flower, (void **)&E.key};
    const char *names[] = {"open", "close", "try", "play", "press", "release", "pedal", "let_go", "bend", "turn", "stand", "seek", "hush", "tempo", "flower", "key"};
    ok = true;
    for (int i = 0; i < 16; i++) { char n[32]; snprintf(n, sizeof n, "plug_%s", names[i]); if (!(*to[i] = dlsym(d, n))) { NSLog(@"PHYZOME: %s is missing", n); ok = false; } }
  });
  return ok;
}
static id read_json(NSData *d) { return d ? [NSJSONSerialization JSONObjectWithData:d options:NSJSONReadingFragmentsAllowed error:nil] : nil; }
static id a(Class c, id v) { return [v isKindOfClass:c] ? v : nil; }
static NSString *words(id v) { return a(NSString.class, v); }
static double number(id v, double other) { NSNumber *n = a(NSNumber.class, v); return n && isfinite(n.doubleValue) ? n.doubleValue : other; }

NSArray<NSDictionary *> *phyzome_ready(void) {
  static NSArray *all; static dispatch_once_t once;
  dispatch_once(&once, ^{ all = a(NSArray.class, read_json([NSData dataWithContentsOfURL:[phyzome_bundle() URLForResource:@"ready" withExtension:@"json"]])) ?: @[]; });
  return all;
}
NSDictionary *phyzome_try(NSString *text) {
  static NSCache *known; static dispatch_once_t once; dispatch_once(&once, ^{ known = [NSCache new]; known.countLimit = 64; });
  NSDictionary *was = [known objectForKey:text]; if (was) return was;
  size_t size = 1 << 18; uint8_t *out = calloc(1, size); const char *t = text.UTF8String;
  uint32_t n = t ? E.try_it(t, strlen(t), out, size) : 0;
  NSDictionary *o = n && n <= size ? a(NSDictionary.class, read_json([NSData dataWithBytes:out length:n])) : nil; free(out);
  if (!o[@"why"] && !words(o[@"preset"])) o = @{@"why": @"it cannot be played"};
  [known setObject:o forKey:text]; return o;
}

// The number a host knows a knob by comes from its id alone (FNV-1a). So "tone" is the same knob in every sound, and one that is not there is nobody.
static UInt32 param_of(const char *id) { UInt32 h = 2166136261u; for (; *id; id++) h = (h ^ (uint8_t)*id) * 16777619u; return h & 0x7fffffff; }
void text_into(char *to, size_t n, const char *t) {
  size_t c = strlen(t = t ? t : ""); if (c >= n) { c = n - 1; while (c && ((uint8_t)t[c] & 0xc0) == 0x80) c--; } // not inside a letter
  memcpy(to, t, c); to[c] = 0;
}
static void put(char *to, size_t n, id s) { text_into(to, n, [words(s) UTF8String]); }
static char *kept_text(NSString *s) { const char *t = s.UTF8String; return strdup(t ? t : ""); } // half a letter, which a project's file can hold, has no text

Sound *sound_open(NSDictionary *what, double bpm, NSString **why) {
  NSString *preset = words(what[@"preset"]); NSDictionary *at = a(NSDictionary.class, what[@"knobs"]); NSString *no = @"it cannot be played";
  if (!preset || !preset.UTF8String) { if (why) *why = no; return NULL; }
  NSMutableDictionary *turned = [NSMutableDictionary dictionary];
  for (NSString *k in at) if (words(k).UTF8String && a(NSNumber.class, at[k]) && isfinite([at[k] doubleValue])) turned[k] = at[k];
  double gain = fmax(0, fmin(number(what[@"gain"], 1), 1.995262)); size_t size = 1 << 18; uint8_t *out = calloc(1, size); const char *t = preset.UTF8String;
  uint64_t h = 0; NSDictionary *list = nil;
  // A knob a later version of the sound no longer has, or with other ends, must not keep a project from opening: then once more with the sound's own places.
  for (int once = 0; once < 2 && !h; once++) {
    NSData *set = turned.count && !once ? [NSJSONSerialization dataWithJSONObject:turned options:0 error:nil] : NSData.data;
    memset(out, 0, size); h = E.open(t, strlen(t), set.length ? set.bytes : "", set.length, gain, bpm, out, size - 1);
    list = a(NSDictionary.class, read_json([NSData dataWithBytes:out length:strlen((char *)out)]));
    if (!turned.count) break;
  }
  free(out);
  if (!h) { if (why) *why = words(list[@"why"]) ?: no; return NULL; }
  Sound *s = calloc(1, sizeof *s); s->engine = h; s->gain = gain; s->bpm = bpm; s->preset = strdup(t);
  NSDictionary *part = a(NSArray.class, list[@"parts"]) ? [list[@"parts"] firstObject] : nil, *sound = a(NSDictionary.class, part[@"sound"]); NSArray *ks = a(NSArray.class, sound[@"knobs"]);
  s->title = kept_text(words(what[@"title"]) ?: words(sound[@"title"]) ?: @"Sound"); s->maker = kept_text(words(what[@"maker"])); s->ready = kept_text(words(what[@"ready"]));
  NSDictionary *own = a(NSDictionary.class, [a(NSDictionary.class, read_json([preset dataUsingEncoding:NSUTF8StringEncoding])) objectForKey:@"set"]);
  // The few first, in the sound's own order, then the rest; so a host lists them as the window does.
  for (int round = 0; round < 2; round++) for (NSUInteger i = 0; i < ks.count; i++) {
    NSDictionary *k = a(NSDictionary.class, ks[i]); NSString *id_ = words(k[@"id"]); if (!id_.length || s->knobs == KNOBS) continue;
    int main = (int)number(k[@"main"], 0); if ((main > 0) != (round == 0) || !number(k[@"hand"], 0)) continue;
    // Volume and place are the host's.
    if ([id_ isEqual:@"mix.gain"] || [id_ isEqual:@"mix.pan"]) continue;
    bool track = [id_ hasPrefix:@"mix."]; Knob *q = &s->knob[s->knobs++];
    put(q->id, 64, id_); put(q->name, 64, [id_ isEqual:@"mix.width"] ? @"Stereo width" : k[@"name"]); put(q->unit, 16, k[@"unit"]);
    NSArray *ends = a(NSArray.class, k[@"ends"]); if (ends.count == 2) { put(q->less, 32, ends[0]); put(q->more, 32, ends[1]); }
    q->low = number(k[@"low"], 0); q->high = number(k[@"high"], 1); q->logs = [k[@"scale"] isEqual:@"log"]; q->main = main; q->index = (int)i;
    // Home is where whoever made the sound left it.
    q->was = q->start = track ? number(k[@"start"], 0) : number(own[id_], number(k[@"start"], 0));
    q->param = param_of(q->id); for (int j = 0; j < s->knobs - 1; j++) if (s->knob[j].param == q->param) { q->param = (q->param + 1) & 0x7fffffff; j = -1; }
    atomic_store(&q->value, turned[id_] ? fmaxf(q->low, fminf(q->high, number(turned[id_], q->start))) : q->start);
  }
  // Main knobs by their place.
  for (int i = 1; i < s->knobs; i++) for (int j = i; j > 0 && s->knob[j].main && s->knob[j].main < s->knob[j - 1].main; j--) { Knob t; memcpy(&t, &s->knob[j], sizeof t); memcpy(&s->knob[j], &s->knob[j - 1], sizeof t); memcpy(&s->knob[j - 1], &t, sizeof t); }
  return s;
}
void sound_close(Sound *s) { if (!s) return; E.close(s->engine); free(s->preset); free(s->title); free(s->maker); free(s->ready); free(s); }
Knob *sound_knob(Sound *s, AudioUnitParameterID param) { for (int i = 0; s && i < s->knobs; i++) if (s->knob[i].param == param) return &s->knob[i]; return NULL; }
static NSDictionary *moved(Sound *s, bool track) {
  NSMutableDictionary *o = [NSMutableDictionary dictionary];
  for (int i = 0; i < s->knobs; i++) { Knob *k = &s->knob[i]; float v = atomic_load(&k->value); if (v != k->was && (track || strncmp(k->id, "mix.", 4))) o[@(k->id)] = @((double)v); }
  return o;
}
NSString *sound_turned(Sound *s, bool track) { NSDictionary *o = moved(s, track); return o.count ? [[NSString alloc] initWithData:[NSJSONSerialization dataWithJSONObject:o options:0 error:nil] encoding:NSUTF8StringEncoding] : @""; }
NSDictionary *sound_kept(Sound *s) { return @{@"title": @(s->title), @"maker": @(s->maker), @"ready": @(s->ready), @"gain": @(s->gain), @"preset": @(s->preset), @"knobs": moved(s, true)}; }

void plug_free_gone(Plug *p) {
  Sound *g[64]; os_unfair_lock_lock(&p->play); int n = p->many_gone; memcpy(g, p->gone, n * sizeof *g); p->many_gone = 0; os_unfair_lock_unlock(&p->play);
  for (int i = 0; i < n; i++) sound_close(g[i]);
}
// Another sound. Where the host is playing it waits for the sound thread, which fades the old one out first; else it is there at once.
bool plug_take(Plug *p, NSDictionary *what, NSString **why) {
  plug_free_gone(p);
  os_unfair_lock_lock(&p->play); double bpm = p->bpm; os_unfair_lock_unlock(&p->play);
  Sound *s = sound_open(what, bpm, why), *late = NULL; if (!s) return false;
  uint64_t t = atomic_load(&p->rendered); bool plays = atomic_load(&p->ready) && t && clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - t < 200000000ull;
  os_unfair_lock_lock(&p->play); os_unfair_lock_lock(&p->table);
  s->number = ++p->count; late = p->next; p->next = NULL;
  // Never full: what was played out was let go above, and the sound thread puts one there for each that came.
  if (plays) p->next = s; else { if (p->now) p->gone[p->many_gone++] = p->now; p->now = s; if (atomic_load(&p->ready)) play_reset(p); }
  p->shown = s; p->preset_name = @(s->title);
  os_unfair_lock_unlock(&p->table); os_unfair_lock_unlock(&p->play);
  sound_close(late); if (!plays) plug_free_gone(p);
  return true;
}
Plug *plug_hold(Plug *p) { atomic_fetch_add(&p->holders, 1); return p; }
void plug_drop(Plug *p) {
  if (atomic_fetch_sub(&p->holders, 1) != 1) return;
  plug_free_gone(p); sound_close(p->next); sound_close(p->now); p->preset_name = nil;
  free(p->l); free(p->r); free(p->el); free(p->er); free(p);
}
