// Build with make from the project root.
// No CoreAudio linkage or hardware access. All three HAL calls are simulated.
#include <CoreAudio/CoreAudio.h>
#include <CoreFoundation/CoreFoundation.h>
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

typedef struct {
    UInt32 transport, streams, alive;
    CFStringRef name, uid;
} Fake;
static Fake fake[10];
static AudioDeviceID ids[] = {2, 3, 4, 5, 6, 7, 8, 9};
static AudioDeviceID active = 2;
static int writes, ignore_write;
static const char *status;

static OSStatus size_of(AudioObjectID id, const AudioObjectPropertyAddress *addr, UInt32 *size) {
    if (id == kAudioObjectSystemObject) {
        assert(addr->mSelector == kAudioHardwarePropertyDevices);
        *size = sizeof ids;
    } else {
        assert(addr->mSelector == kAudioDevicePropertyStreams && addr->mScope == kAudioObjectPropertyScopeInput);
        *size = fake[id].streams * sizeof(AudioStreamID);
    }
    return noErr;
}

static OSStatus fetch(AudioObjectID id, const AudioObjectPropertyAddress *addr, UInt32 *size, void *data) {
    assert(addr->mScope == kAudioObjectPropertyScopeGlobal);
    switch (addr->mSelector) {
        case kAudioHardwarePropertyDevices:
            assert(*size == sizeof ids);
            memcpy(data, ids, sizeof ids);
            break;
        case kAudioHardwarePropertyDefaultInputDevice: *(AudioDeviceID *)data = active; break;
        case kAudioDevicePropertyDeviceIsAlive: *(UInt32 *)data = fake[id].alive; break;
        case kAudioDevicePropertyTransportType: *(UInt32 *)data = fake[id].transport; break;
        case kAudioObjectPropertyName: *(CFStringRef *)data = CFRetain(fake[id].name); break;
        case kAudioDevicePropertyDeviceUID: *(CFStringRef *)data = CFRetain(fake[id].uid); break;
        default: assert(0);
    }
    return noErr;
}

static OSStatus save(AudioObjectID id, const AudioObjectPropertyAddress *addr, UInt32 size, const void *data) {
    assert(id == kAudioObjectSystemObject && addr->mSelector == kAudioHardwarePropertyDefaultInputDevice);
    assert(size == sizeof active && addr->mScope == kAudioObjectPropertyScopeGlobal);
    writes++;
    if (!ignore_write) memcpy(&active, data, size);
    return noErr;
}

#define AudioObjectGetPropertyDataSize(i,a,q,d,s) size_of(i,a,s)
#define AudioObjectGetPropertyData(i,a,q,d,s,p) fetch(i,a,s,p)
#define AudioObjectSetPropertyData(i,a,q,d,s,p) save(i,a,s,p)
#define usleep(t) ((void)0)
#define puts(s) (status = (s))
#define fputs(s,stream) ((void)0)
#define main app_main
#include "InputDevice.c"
#undef main
#undef puts
#undef fputs

int main(void) {
    fake[2] = (Fake){kAudioDeviceTransportTypeUSB, 1, 1, CFSTR(" AU05 "), NULL};
    fake[3] = (Fake){kAudioDeviceTransportTypeBuiltIn, 1, 1, CFSTR("MacBook Pro 麦克风"), CFSTR("other")};
    fake[4] = (Fake){kAudioDeviceTransportTypeBuiltIn, 1, 1, CFSTR("Mic"), CFSTR("BuiltInMicrophoneDevice")};
    fake[5] = (Fake){kAudioDeviceTransportTypeUSB, 1, 1, CFSTR("AU05 extra"), NULL};
    fake[6] = (Fake){kAudioDeviceTransportTypeUSB, 0, 1, CFSTR("AU05"), NULL};
    fake[7] = (Fake){kAudioDeviceTransportTypeVirtual, 1, 1, CFSTR("AU05"), NULL};
    fake[8] = (Fake){kAudioDeviceTransportTypeUSB, 1, 0, CFSTR("AU05"), NULL};
    fake[9] = (Fake){kAudioDeviceTransportTypeBuiltIn, 1, 1, CFSTR("Headset"), CFSTR("headset")};
    char *query[] = {"test", "status"}, *usb[] = {"test", "set", "au05"}, *mic[] = {"test", "set", "builtin"};
    assert(app_main(2, query) == 0 && !strcmp(status, "au05"));
    assert(app_main(3, usb) == 0 && !writes);
    assert(app_main(3, mic) == 0 && writes == 1 && active == 4);
    assert(app_main(2, query) == 0 && !strcmp(status, "builtin"));
    active = 9;
    assert(app_main(2, query) == 0 && !strcmp(status, "other"));
    enum Kind selected;
    assert(check_pair(&selected) && selected == OTHER);
    assert(select_input(AU05, 1) == 5 && select_input(BUILTIN, 1) == 5 && writes == 1 && active == 9);
    fake[4].streams = 0;
    assert(app_main(3, mic) == 0 && active == 3);
    fake[8].alive = 1;
    assert(!check_pair(&selected));
    assert(app_main(3, usb) == 3 && writes == 2);
    fake[8].alive = 0;
    ignore_write = 1;
    assert(app_main(3, usb) == 4 && writes == 3 && active == 3);
    ignore_write = 0;
    assert(app_main(3, usb) == 0 && writes == 4 && active == 2);
    puts("ok - simulated input selection, ambiguity, idempotence, readback and output isolation");
}
