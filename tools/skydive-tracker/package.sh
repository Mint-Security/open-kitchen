#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

app="Skydive Tracker.app"
archive=Skydive-Tracker-Mac.zip
version=$(plutil -extract CFBundleShortVersionString raw -o - resources/Info.plist)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$1" == "skydive-tracker--v$version" ]] || {
  echo "Expected tag skydive-tracker--v$version" >&2
  exit 1
}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
ditto -c -k --norsrc --noextattr --keepParent "build/$app" "$work/$archive"
ditto -x -k "$work/$archive" "$work/check"
bundle="$work/check/$app"
cmp resources/Info.plist "$bundle/Contents/Info.plist"
cmp resources/Tracker.icns "$bundle/Contents/Resources/Tracker.icns"
cmp resources/Mint.svg "$bundle/Contents/Resources/Mint.svg"
codesign --verify --strict --deep "$bundle"
for arch in arm64 x86_64; do
  lipo "$bundle/Contents/MacOS/SkydiveTracker" -verify_arch "$arch"
done

digest=$(shasum -a 256 "$work/$archive" | cut -d ' ' -f1)
sed "s/@VERSION@/$version/g; s/@SHA256@/$digest/g" install-mac.sh.in > "$work/install-mac.sh"
/bin/sh -n "$work/install-mac.sh"
(cd "$work" && shasum -a 256 "$archive" install-mac.sh > SHA256SUMS)
mkdir -p build/release
cp "$work/$archive" "$work/install-mac.sh" "$work/SHA256SUMS" build/release/
