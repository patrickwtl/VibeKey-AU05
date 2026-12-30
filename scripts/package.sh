#!/bin/sh
# Assemble only the named files. Never copy a development directory into the app.
set -eu
cd "$(dirname "$0")/.."
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
app="dist/Vibe Key.app"
version=$(plutil -extract CFBundleShortVersionString raw app/Info.plist)
case "$1" in
    app)
        mkdir -p dist
        temp=$(mktemp -d "dist/.app.XXXXXXXX")
        trap 'rm -rf "$temp"' EXIT
        bundle="$temp/Vibe Key.app"
        root="$bundle/Contents"
        mkdir -p "$root/MacOS" "$root/Helpers" "$root/Resources"
        install -m 755 .build/VibeKey "$root/MacOS/VibeKey"
        install -m 755 .build/VibeKeyAU05 "$root/Helpers/VibeKeyAU05"
        install -m 644 app/Info.plist "$root/Info.plist"
        install -m 644 .build/VibeKey.icns service.sh LICENSE "$root/Resources"
        plutil -lint "$root/Info.plist"
        codesign --verify --strict "$root/Helpers/VibeKeyAU05"
        codesign --force --sign - "$bundle"
        codesign --verify --deep --strict "$bundle"
        if [ -e "$app" ]; then
            [ ! -L "$app" ] && [ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" = local.vibekey.au05.manager ] ||
                { echo '目标位置已有其他应用。' >&2; exit 1; }
            mv "$app" "$temp/previous.app"
        fi
        mv "$bundle" "$app"
        echo "$app" ;;
    zip)
        codesign --verify --deep --strict "$app"
        name="VibeKey-AU05-$version-macOS-universal.zip"
        cd dist
        # -X omits macOS resource metadata, including per-file owner IDs.
        temp=$(mktemp -d .zip.XXXXXXXX)
        trap 'rm -rf "$temp"' EXIT
        zip -X -q -r "$temp/$name" 'Vibe Key.app'
        unzip -q "$temp/$name" -d "$temp/check"
        codesign --verify --deep --strict "$temp/check/Vibe Key.app"
        mv "$temp/$name" "$name"
        shasum -a 256 "$name" > "$name.sha256"
        cat "$name.sha256" ;;
    *) exit 2 ;;
esac
