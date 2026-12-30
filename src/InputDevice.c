// Build with make from the project root.
#include <CoreAudio/CoreAudio.h>
#include <CoreFoundation/CoreFoundation.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static const AudioObjectPropertyAddress default_input = {
    kAudioHardwarePropertyDefaultInputDevice, kAudioObjectPropertyScopeGlobal, 0
};

static int get(AudioObjectID id, AudioObjectPropertySelector key, void *p, UInt32 size) {
    AudioObjectPropertyAddress addr = {key, kAudioObjectPropertyScopeGlobal, 0};
    UInt32 bytes = size;
    return AudioObjectGetPropertyData(id, &addr, 0, NULL, &bytes, p) == noErr && bytes == size;
}

static AudioDeviceID current(void) {
    AudioDeviceID id;
    return get(kAudioObjectSystemObject, default_input.mSelector, &id, sizeof id)
        ? id : kAudioObjectUnknown;
}

#include "InputDevice.h"
typedef struct { AudioDeviceID id; int rank; } Match;

static enum Kind classify(AudioDeviceID id, int *rank) {
    AudioObjectPropertyAddress inputs = {kAudioDevicePropertyStreams, kAudioObjectPropertyScopeInput, 0};
    UInt32 bytes, transport, alive;
    if (AudioObjectGetPropertyDataSize(id, &inputs, 0, NULL, &bytes) != noErr || bytes < sizeof(AudioStreamID)
        || !get(id, kAudioDevicePropertyDeviceIsAlive, &alive, sizeof alive) || !alive
        || !get(id, kAudioDevicePropertyTransportType, &transport, sizeof transport)
        || (transport != kAudioDeviceTransportTypeUSB && transport != kAudioDeviceTransportTypeBuiltIn))
        return OTHER;

    // A wired headset jack can also report the BuiltIn transport.
    if (transport == kAudioDeviceTransportTypeBuiltIn) {
        CFStringRef uid = NULL;
        if (get(id, kAudioDevicePropertyDeviceUID, &uid, sizeof uid) && uid) {
            int exact = CFEqual(uid, CFSTR("BuiltInMicrophoneDevice"));
            CFRelease(uid);
            if (exact) {
                *rank = 2;
                return BUILTIN;
            }
        }
    }
    CFStringRef name = NULL;
    if (!get(id, kAudioObjectPropertyName, &name, sizeof name) || !name) return OTHER;
    CFMutableStringRef trimmed = CFStringCreateMutableCopy(NULL, 0, name);
    CFRelease(name);
    if (!trimmed) return OTHER;
    CFStringTrimWhitespace(trimmed);
    enum Kind kind = OTHER;
    if (transport == kAudioDeviceTransportTypeUSB &&
        CFStringCompare(trimmed, CFSTR("AU05"), kCFCompareCaseInsensitive) == kCFCompareEqualTo)
        kind = AU05;
    if (transport == kAudioDeviceTransportTypeBuiltIn &&
        CFStringHasPrefix(trimmed, CFSTR("MacBook Pro"))) kind = BUILTIN;
    CFRelease(trimmed);
    *rank = 1;
    return kind;
}

static int lookup(Match matches[3]) {
    AudioObjectPropertyAddress list = {kAudioHardwarePropertyDevices, kAudioObjectPropertyScopeGlobal, 0};
    UInt32 bytes;
    if (AudioObjectGetPropertyDataSize(kAudioObjectSystemObject, &list, 0, NULL, &bytes) != noErr ||
        !bytes || bytes % sizeof(AudioDeviceID)) return 0;
    AudioDeviceID *ids = malloc(bytes);
    if (!ids || !get(kAudioObjectSystemObject, list.mSelector, ids, bytes)) {
        free(ids);
        return 0;
    }
    for (size_t i = 0; i < bytes / sizeof *ids; i++) {
        int rank = 0;
        enum Kind kind = classify(ids[i], &rank);
        if (kind == OTHER) continue;
        Match *m = &matches[kind];
        if (rank > m->rank) *m = (Match){ids[i], rank};
        else if (rank == m->rank) m->id = kAudioObjectUnknown;
    }
    free(ids);
    return 1;
}

int check_pair(enum Kind *selected) {
    Match matches[3] = {0};
    if (!lookup(matches) || !matches[AU05].id || !matches[BUILTIN].id) return 0;
    AudioDeviceID now = current();
    if (!now) return 0;
    *selected = now == matches[AU05].id ? AU05 : now == matches[BUILTIN].id ? BUILTIN : OTHER;
    return 1;
}

int select_input(enum Kind want, int automatic) {
    Match matches[3] = {0};
    AudioDeviceID now;
    if (!lookup(matches) || !(now = current())) {
        fputs("无法读取音频输入。\n", stderr);
        return 2;
    }
    if (want == OTHER) {
        puts(now == matches[AU05].id ? "au05" : now == matches[BUILTIN].id ? "builtin" : "other");
        return 0;
    }
    AudioDeviceID target = matches[want].id;
    if (!target) {
        fputs("未找到唯一匹配的目标麦克风。\n", stderr);
        return 3;
    }
    if (now == target) return 0;
    if (automatic && (now != matches[want == AU05 ? BUILTIN : AU05].id || current() != now))
        return 5;  // another microphone was selected manually
    if (AudioObjectSetPropertyData(kAudioObjectSystemObject, &default_input, 0, NULL,
                                   sizeof target, &target) == noErr) {
        for (int i = 0; i < 20; ++i) {
            usleep(50000);
            if (current() == target) return 0;
        }
    }
    fputs("未能确认默认麦克风已切换。\n", stderr);
    return 4;
}

#ifndef INPUT_DEVICE_LIBRARY
int main(int argc, char **argv) {
    if (argc == 3 && !strcmp(argv[1], "set") && !strcmp(argv[2], "au05")) return select_input(AU05, 0);
    if (argc == 3 && !strcmp(argv[1], "set") && !strcmp(argv[2], "builtin")) return select_input(BUILTIN, 0);
    if (argc == 2 && !strcmp(argv[1], "status")) return select_input(OTHER, 0);
    fputs("用法  InputDevice status | set au05 | set builtin\n", stderr);
    return 1;
}
#endif
