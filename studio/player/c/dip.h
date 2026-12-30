// A block that came too late is heard as a short dip, not as a crack. For each sound card's own call: `dips` with the
// finished block. Takes no memory and waits for nothing; one that is in time is not touched, not even by a times 1.
//
// `late`: making it took longer than it lasts. The card may still play it, in part or not at all, so it goes down to
// nothing within itself: whatever is played of it, the next one begins from nothing.
// Late again and again: silence until one is in time, since nothing can be promised of any of them.
// `gap`: the card played something else before it (it jumped over a time): it begins from nothing.
// What cannot be mended here: where the card has nothing to play, the sound before it breaks off. Nobody knows that
// while the block before is made.
#ifndef PZ_DIP
#define PZ_DIP
#include <stddef.h>
#include <stdint.h>
#define PZ_UP 240u          // frames until all is heard again: 5 ms at 48 kHz

typedef struct { uint32_t missing, late; } Dip;   // frames until all is heard again, 0: all is heard; whether the one before was late

static int dips(Dip *d, float *out, size_t frames, int late, int gap) {
    if (!late && !gap && d->missing == 0u) return 0;
    if (gap) d->missing = PZ_UP;
    // The gap that a late block leaves is counted with it.
    const int again = d->late != 0u && gap;
    d->late = late ? 1u : 0u;
    if (late) {
        const float from = (float)(PZ_UP - d->missing) / (float)PZ_UP;
        for (size_t i = 0; i < frames; i++) {
            const float g = from * (float)(frames - 1u - i) / (float)frames;
            out[2u * i] *= g; out[2u * i + 1u] *= g;
        }
        d->missing = PZ_UP;
        return 1;
    }
    for (size_t i = 0; i < frames && d->missing > 0u; i++) {
        d->missing--;
        const float g = (float)(PZ_UP - d->missing) / (float)PZ_UP;
        out[2u * i] *= g; out[2u * i + 1u] *= g;
    }
    return gap && !again;
}
#endif
