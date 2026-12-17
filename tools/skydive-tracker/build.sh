#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cache="${SWIFT_MODULE_CACHE_PATH:-$work/cache}"
app="build/Skydive Tracker.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp resources/Info.plist "$app/Contents/"
cp resources/Tracker.icns resources/Mint.svg resources/linkedin.svg resources/x.svg "$app/Contents/Resources/"
for arch in arm64 x86_64; do
  swiftc -module-cache-path "$cache" -O -target "$arch-apple-macos14" \
    src/*.swift -o "$work/$arch"
done
lipo -create "$work/arm64" "$work/x86_64" -output "$app/Contents/MacOS/SkydiveTracker"
codesign --force --options runtime --sign - "$app"
codesign --verify --strict --deep "$app"
