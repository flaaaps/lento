#!/bin/zsh
# Builds the app for the simulator and prints only errors and warnings.
cd "$(dirname "$0")/.."
xcodebuild "${1:-build}" -project Lento.xcodeproj -scheme Lento -destination "platform=iOS Simulator,name=${DEVICE:-iPhone 17}" -derivedDataPath build -quiet 2>&1 | grep -E "^/.*(error|warning):|^(error|ld):" | sort -u | sed "s|$PWD/||" | cut -c1-320
exit ${pipestatus[1]}
