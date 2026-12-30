// Only the dedicated AU05 vendor interface. Never open its consumer/keyboard interface.
#ifndef VIBE_RECEIVER_H
#define VIBE_RECEIVER_H
#include <IOKit/hid/IOHIDManager.h>
#include <IOKit/hid/IOHIDKeys.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static void number(CFMutableDictionaryRef dict, CFStringRef key, int value) {
    CFNumberRef n = CFNumberCreate(NULL, kCFNumberIntType, &value);
    CFDictionarySetValue(dict, key, n);
    CFRelease(n);
}
static IOHIDDeviceRef find_vendor(void) {
    IOHIDManagerRef mgr = IOHIDManagerCreate(NULL, kIOHIDOptionsTypeNone);
    if (!mgr) return NULL;
    CFMutableDictionaryRef d = CFDictionaryCreateMutable(NULL, 0,
        &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    number(d, CFSTR(kIOHIDVendorIDKey), 0xfff1);
    number(d, CFSTR(kIOHIDProductIDKey), 0x00dd);
    number(d, CFSTR(kIOHIDDeviceUsagePageKey), 0xfffc);
    number(d, CFSTR(kIOHIDDeviceUsageKey), 1);
    CFDictionarySetValue(d, CFSTR(kIOHIDTransportKey), CFSTR("USB"));
    IOHIDManagerSetDeviceMatching(mgr, d);
    CFRelease(d);
    CFSetRef set = IOHIDManagerCopyDevices(mgr);
    IOHIDDeviceRef device = NULL;
    if (set && CFSetGetCount(set) == 1) {
        const void *entry;
        CFSetGetValues(set, &entry);
        IOHIDDeviceRef item = (IOHIDDeviceRef)entry;
        CFTypeRef name = IOHIDDeviceGetProperty(item, CFSTR(kIOHIDProductKey));
        CFTypeRef pairs = IOHIDDeviceGetProperty(item, CFSTR(kIOHIDDeviceUsagePairsKey));
        if (name && CFEqual(name, CFSTR("AU05")) && pairs &&
            CFGetTypeID(pairs) == CFArrayGetTypeID() && CFArrayGetCount(pairs) == 1 &&
            IOHIDDeviceConformsTo(item, 0xfffc, 1))
            device = (IOHIDDeviceRef)CFRetain(item);
    }
    if (set) CFRelease(set);
    CFRelease(mgr);
    return device;
}
#endif
