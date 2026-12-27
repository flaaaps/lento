#!/bin/zsh
# Starts the built app with sample data and saves a screenshot.
#   Scripts/screens.sh <file.png> [launch arguments…]
# Environment: DEVICE (simulator name), WAIT (seconds, default 3)
set -e
cd "$(dirname "$0")/.."
device="${DEVICE:-lento A}"
out="$1"; shift
xcrun simctl terminate "$device" app.studypilot.lento >/dev/null 2>&1 || true
xcrun simctl launch "$device" app.studypilot.lento -lentoTesting "$@" >/dev/null
sleep "${WAIT:-3}"
xcrun simctl io "$device" screenshot "$out" >/dev/null 2>&1
