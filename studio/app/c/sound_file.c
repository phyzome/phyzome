// Sound files by the Mac's own coders: a small file (AAC in .m4a) is made, and any file the Mac can read is read. Only files;
// no device is ever opened here.
#include <errno.h>
#include <limits.h>
#include <signal.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <AudioToolbox/AudioToolbox.h>
#include <stdint.h>
#include <stdlib.h>

typedef struct { ExtAudioFileRef file; uint32_t channels; double rate; int64_t frames; } Sound;

static CFURLRef url_of(const uint8_t *path, size_t n) { return CFURLCreateFromFileSystemRepresentation(NULL, path, (CFIndex)n, false); }
static AudioStreamBasicDescription floats(double rate, uint32_t channels) {
    AudioStreamBasicDescription d = {0};
    d.mSampleRate = rate;
    d.mFormatID = kAudioFormatLinearPCM;
    d.mFormatFlags = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked | kAudioFormatFlagsNativeEndian;
    d.mBitsPerChannel = 32;
    d.mChannelsPerFrame = channels;
    d.mFramesPerPacket = 1;
    d.mBytesPerFrame = d.mBytesPerPacket = 4 * channels;
    return d;
}
static AudioBufferList one_of(const float *x, uint32_t channels, uint32_t frames) {
    AudioBufferList b;
    b.mNumberBuffers = 1;
    b.mBuffers[0].mNumberChannels = channels;
    b.mBuffers[0].mDataByteSize = frames * channels * 4;
    b.mBuffers[0].mData = (void *)x;
    return b;
}

// A new .m4a with two channels at 48 kHz; nothing may lie there yet. 0: it cannot be made.
uint64_t pz_sound_new(const uint8_t *path, size_t n, uint32_t bits) {
    CFURLRef url = url_of(path, n);
    if (!url) return 0;
    AudioStreamBasicDescription out = {0}, in = floats(48000, 2);
    out.mSampleRate = 48000;
    out.mFormatID = kAudioFormatMPEG4AAC;
    out.mChannelsPerFrame = 2;
    Sound *s = calloc(1, sizeof *s);
    OSStatus bad = s ? ExtAudioFileCreateWithURL(url, kAudioFileM4AType, &out, NULL, 0, &s->file) : -1;
    CFRelease(url);
    if (bad) { free(s); return 0; }
    // The coder of the Mac itself, so that every Mac makes the same.
    UInt32 maker = 'appl', size = sizeof(AudioConverterRef);
    ExtAudioFileSetProperty(s->file, kExtAudioFileProperty_CodecManufacturer, sizeof maker, &maker);
    AudioConverterRef way = NULL;
    CFArrayRef none = NULL;
    if (ExtAudioFileSetProperty(s->file, kExtAudioFileProperty_ClientDataFormat, sizeof in, &in)
        || ExtAudioFileGetProperty(s->file, kExtAudioFileProperty_AudioConverter, &size, &way) || !way
        || AudioConverterSetProperty(way, kAudioConverterEncodeBitRate, sizeof bits, &bits)
        || ExtAudioFileSetProperty(s->file, kExtAudioFileProperty_ConverterConfig, sizeof none, &none)) {
        ExtAudioFileDispose(s->file);
        free(s);
        return 0;
    }
    s->channels = 2;
    return (uint64_t)(uintptr_t)s;
}
// The next frames, left and right in turn. 0: it did not take them.
uint32_t pz_sound_write(uint64_t h, const float *x, size_t n) {
    Sound *s = (Sound *)(uintptr_t)h;
    AudioBufferList b = one_of(x, 2, (uint32_t)(n / 2));
    return ExtAudioFileWrite(s->file, (UInt32)(n / 2), &b) == noErr;
}

// Why the last file could not be opened: 1 it is no sound the Mac knows, 2 it is protected, 3 it has more than two channels.
// The answer is a handle, or this number.
uint64_t pz_sound_open(const uint8_t *path, size_t n) {
    CFURLRef url = url_of(path, n);
    if (!url) return 1;
    Sound *s = calloc(1, sizeof *s);
    OSStatus bad = s ? ExtAudioFileOpenURL(url, &s->file) : -1;
    CFRelease(url);
    if (bad) { free(s); return 1; }
    AudioStreamBasicDescription is = {0};
    UInt32 size = sizeof is;
    uint64_t why = 0;
    if (ExtAudioFileGetProperty(s->file, kExtAudioFileProperty_FileDataFormat, &size, &is) || !(is.mSampleRate > 0)) why = 1;
    else if (is.mFormatID == 'drms' || is.mFormatID == 'aavd' || is.mFormatID == 'p608') why = 2;
    else if (is.mChannelsPerFrame < 1 || is.mChannelsPerFrame > 2) why = 3;
    else {
        s->channels = is.mChannelsPerFrame;
        s->rate = is.mSampleRate;
        AudioStreamBasicDescription out = floats(s->rate, s->channels);
        size = sizeof s->frames;
        if (ExtAudioFileGetProperty(s->file, kExtAudioFileProperty_FileLengthFrames, &size, &s->frames)) s->frames = 0;
        if (ExtAudioFileSetProperty(s->file, kExtAudioFileProperty_ClientDataFormat, sizeof out, &out)) why = 1;
    }
    if (why) { ExtAudioFileDispose(s->file); free(s); return why; }
    return (uint64_t)(uintptr_t)s;
}
uint32_t pz_sound_channels(uint64_t h) { return ((Sound *)(uintptr_t)h)->channels; }
double pz_sound_rate(uint64_t h) { return ((Sound *)(uintptr_t)h)->rate; }
// As the file says it; a few kinds only guess.
uint64_t pz_sound_frames(uint64_t h) { int64_t f = ((Sound *)(uintptr_t)h)->frames; return f > 0 ? (uint64_t)f : 0; }
// The next frames, the channels in turn. How many; 0 at the end; UINT64_MAX: the rest cannot be read.
uint64_t pz_sound_read(uint64_t h, float *out, size_t n) {
    Sound *s = (Sound *)(uintptr_t)h;
    UInt32 frames = (UInt32)(n / s->channels);
    AudioBufferList b = one_of(out, s->channels, frames);
    return ExtAudioFileRead(s->file, &frames, &b) ? UINT64_MAX : frames;
}
// Closes it; only now a new file is whole. 0: its end could not be written.
uint32_t pz_sound_end(uint64_t h) {
    Sound *s = (Sound *)(uintptr_t)h;
    OSStatus bad = ExtAudioFileDispose(s->file);
    free(s);
    return bad == noErr;
}

// ---- what an export left behind

/// Whether this program still runs; one that is somebody else's does.
uint32_t pz_sound_maker_runs(uint64_t pid) { return pid > 0 && pid < INT32_MAX && kill((pid_t)pid, 0) != 0 && errno == ESRCH ? 0 : 1; }

/// How long nobody has written to it; 0 where that cannot be told, or if it is no ordinary file.
uint64_t pz_sound_seconds_old(const uint8_t *at, size_t n) {
    char path[PATH_MAX];
    struct stat s;
    if (n >= sizeof path) return 0;
    memcpy(path, at, n);
    path[n] = 0;
    if (lstat(path, &s) != 0 || !S_ISREG(s.st_mode)) return 0;
    time_t now = time(NULL);
    return now > s.st_mtime ? (uint64_t)(now - s.st_mtime) : 0;
}
