#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
swiftc src/History.swift tests/HistoryTests.swift -o "$work/history-tests"
"$work/history-tests"
swiftc src/History.swift src/ClickObserver.swift src/LiveClicks.swift tests/ClickTests.swift -o "$work/click-tests"
"$work/click-tests"
