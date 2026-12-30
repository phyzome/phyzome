// For one test: how often this thread gave memory back or took some, counted by the system's own hook
// for its tools (macOS). Its other numbers leave out small pieces that a thread keeps for itself.
#include <stdint.h>
extern void (*malloc_logger)(uint32_t kind, uintptr_t, uintptr_t, uintptr_t, uintptr_t, uint32_t);
static _Thread_local uint64_t counts, times;
static void hook(uint32_t kind, uintptr_t a, uintptr_t b, uintptr_t c, uintptr_t d, uint32_t e) { if (counts && (kind & 6)) times++; }
void count_begins(void) { times = 0; counts = 1; malloc_logger = hook; }
uint64_t count_ends(void) { counts = 0; return times; }

// For another: how many pages of memory were handed to this program so far, because somebody wrote into them first.
#include <sys/resource.h>
uint64_t count_pages(void) { struct rusage r; getrusage(RUSAGE_SELF, &r); return (uint64_t)r.ru_minflt; }
