// The program's own code is read from the disk page by page, when it is first needed. After a cold start that was in the
// first block of a song: 19 or 20 pages, and the block came too late. So whoever opens a sound card has
// every page of the code read before, and looks at them again now and then, since the system may let go of what was not
// used for long. Only from the window's thread, never from the sound's. The system does not let code be locked in memory;
// the program's own tables are locked. The memory of a song is another matter: that is for whoever makes the song.
#ifndef PZ_STAY
#define PZ_STAY
#include <dlfcn.h>
#include <mach-o/loader.h>
#include <stdint.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

// All of the file that `in` belongs to: the program, or a library. Gives the number of pages.
static size_t stays(const void *in, int lock) {
    Dl_info at;
    if (!in || !dladdr(in, &at) || !at.dli_fbase) return 0u;
    const struct mach_header_64 *head = at.dli_fbase;
    if (head->magic != MH_MAGIC_64) return 0u;
    const size_t page = (size_t)getpagesize();
    intptr_t moved = 0;
    size_t pages = 0u;
    for (int turn = 0; turn < 2; turn++) {
        const struct load_command *c = (const void *)(head + 1);
        for (uint32_t k = 0; k < head->ncmds; k++, c = (const void *)((const char *)c + c->cmdsize)) {
            if (c->cmd != LC_SEGMENT_64) continue;
            const struct segment_command_64 *s = (const void *)c;
            if (turn == 0) { if (strcmp(s->segname, "__TEXT") == 0) moved = (intptr_t)head - (intptr_t)s->vmaddr; continue; }
            if (!(s->initprot & VM_PROT_READ) || strcmp(s->segname, "__LINKEDIT") == 0) continue;
            const volatile char *from = (const char *)((intptr_t)s->vmaddr + moved);
            if (lock && !(s->initprot & VM_PROT_EXECUTE)) (void)mlock((const void *)from, s->vmsize);
            for (size_t i = 0; i < s->vmsize; i += page) { (void)from[i]; pages++; }
        }
    }
    return pages;
}
#endif
