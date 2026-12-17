#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

target="$HOME/Applications/Skydive Tracker.app"
previous="$HOME/Applications/Skydive Activity.app"
if [ -e "$previous" ] || [ -L "$previous" ]; then
  echo "Quit Skydive Activity and move $previous out of Applications before installing Skydive Tracker." >&2
  exit 1
fi
if [[ -e "$target" || -L "$target" ]]; then
  echo "An app already exists at $target. Move it aside before installing." >&2
  exit 1
fi
if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Install Apple's Command Line Tools with xcode-select --install, then try again." >&2
  exit 1
fi

echo "Building Skydive Tracker for Mac…"
./build.sh
mkdir -p "$HOME/Applications"
mkdir "$target"
ditto "build/Skydive Tracker.app" "$target"
codesign --verify --strict --deep "$target"
echo "Installed $target"
open "$target"
