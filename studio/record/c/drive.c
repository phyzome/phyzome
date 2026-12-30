// Three things around the disk that Blood's library does not have, or not without a clock.
#include <stdint.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/statvfs.h>
#include <unistd.h>

// Bytes free for this person where `path` lies. All there are if the disk does not say.
uint64_t record_free(const uint8_t *path, size_t n) {
    char name[4096];
    if (n >= sizeof name) return UINT64_MAX;
    memcpy(name, path, n);
    name[n] = 0;
    struct statvfs s;
    if (statvfs(name, &s) != 0) return UINT64_MAX;
    return (uint64_t)s.f_bavail * (uint64_t)s.f_frsize;
}

// The system keeps in memory what was just written, and would hand that back. It has to forget it first.
int32_t record_forget(int32_t fd, uint64_t size) {
    if (size == 0) return 0;
    void *all = mmap(NULL, size, PROT_READ, MAP_SHARED, fd, 0);
    if (all == MAP_FAILED) return 0;
    int good = msync(all, size, MS_INVALIDATE) == 0;
    munmap(all, size);
    return good;
}

// Stands still for so many thousandths of a second, less than one second.
void record_waits(uint32_t ms) { usleep((ms < 999 ? ms : 999) * 1000); }
