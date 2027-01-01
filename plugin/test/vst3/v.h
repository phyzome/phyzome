// A VST3 host for the tests, as plain C. host.mm makes it with the kit's headers alone, so what is tested is not tested with the kit's own helpers.
#import <Cocoa/Cocoa.h>
#include <stdbool.h>
typedef struct { void *v; double rate, beat, bpm; bool plays; double at; uint32_t slice; bool hop, wide, flushes, silent; double worst, sum; int slices; double cycle_from, cycle_to; int e; } VHost;
typedef struct { uint32_t id; float low, high, start; char name[128]; int flags; } VPar;
typedef struct { int begins, performs, ends, restarts, flags, dirty; bool order; } VTold;
#ifdef __cplusplus
extern "C" {
#endif
bool v_load(NSString *path);
bool v_start(VHost *h, double rate, uint32_t slice);
void v_stop(VHost *h);
bool v_rate(VHost *h, double rate, uint32_t slice);
extern void (*v_around)(bool begins); // called right before and after the plugin makes its slice; what this host does for itself stays outside
void v_slice(VHost *h, uint32_t n, float *l, float *r);             // one call of process()
void v_reset(VHost *h);
void v_midi(VHost *h, int status, int a, int b, uint32_t at);       // for the next slice: keys as events, wheel and pedal through the plugin's own mapping
void v_note(VHost *h, bool down, int key, double velocity, uint32_t at);
int v_params(VHost *h, VPar *out);
float v_value(VHost *h, uint32_t id);
int v_turn(VHost *h, uint32_t id, double plain);                    // as a host does it: shown at once, and into the next slice
int v_only_show(VHost *h, uint32_t id, double plain);
void v_point(VHost *h, uint32_t id, double plain, uint32_t at);     // automation: a point in the next slice
double v_there_and_back(VHost *h, uint32_t id, double plain);
bool v_text_back(VHost *h, uint32_t id, double norm, double *back, char *text);
NSData *v_state(VHost *h);
bool v_restore(VHost *h, NSData *d);
uint32_t v_latency(VHost *h);
NSView *v_window(VHost *h);                                         // in a window that is never put on the screen
bool v_shut(NSView *v);
VTold v_told(VHost *h);
void v_deaf(VHost *h);                                              // a host that listens to nothing
#ifdef __cplusplus
}
#endif
