#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
swiftc src/History.swift tests/HistoryTests.swift -o "$work/history-tests"
"$work/history-tests"
swiftc src/History.swift src/InputStats.swift tests/InputStatsTests.swift -o "$work/input-tests"
"$work/input-tests"
swiftc src/History.swift src/ClickObserver.swift src/LiveClicks.swift tests/ClickTests.swift -o "$work/click-tests"
"$work/click-tests"
swiftc src/History.swift src/InputStats.swift src/ClickObserver.swift src/LiveClicks.swift src/Model.swift \
  src/Widget.swift src/Share.swift tests/ShareTests.swift -o "$work/share-tests"
"$work/share-tests"
