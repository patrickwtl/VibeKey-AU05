CC = /usr/bin/clang
CFLAGS = -O2 -Wall -Wextra -Werror -Isrc
TARGET = -arch arm64 -arch x86_64 -mmacosx-version-min=13.0
AUDIO = -framework CoreAudio -framework CoreFoundation
INPUT = src/InputDevice.c src/InputDevice.h

.PHONY: all test app release
all: .build/VibeKeyAU05 .build/InputDevice

.build:
	mkdir -p .build

.build/VibeKeyAU05: src/VibeKeyAU05.c src/LinkEvents.h src/Receiver.h $(INPUT) Makefile | .build
	$(CC) $(CFLAGS) $(TARGET) -DINPUT_DEVICE_LIBRARY $< src/InputDevice.c $(AUDIO) -framework IOKit -o $@
	/usr/bin/codesign --force --sign - $@

.build/InputDevice: $(INPUT) Makefile | .build
	$(CC) $(CFLAGS) $(TARGET) $< $(AUDIO) -o $@

.build/VibeKey: app/Main.m $(INPUT) Makefile | .build
	$(CC) $(CFLAGS) $(TARGET) -fobjc-arc -DINPUT_DEVICE_LIBRARY $< src/InputDevice.c $(AUDIO) -framework AppKit -o $@

.build/VibeKey.icns: app/Icon.m | .build
	$(CC) $(CFLAGS) -fobjc-arc -framework AppKit -framework CoreGraphics $< -o .build/Icon
	.build/Icon .build/VibeKey.iconset
	/usr/bin/iconutil -c icns .build/VibeKey.iconset -o $@

app: .build/VibeKey .build/VibeKeyAU05 .build/VibeKey.icns
	./scripts/package.sh app

release: test app
	./scripts/package.sh zip

.build/test_input_device: tests/test_input_device.c $(INPUT) Makefile | .build
	$(CC) $(CFLAGS) $< -framework CoreFoundation -o $@

.build/test_events: tests/test_events.c src/LinkEvents.h Makefile | .build
	$(CC) $(CFLAGS) $< -o $@

test: .build/test_input_device .build/test_events
	.build/test_input_device
	.build/test_events
	/usr/bin/perl -c verify_cycle.pl
	./tests/test_service.sh
