#!/bin/zsh
# Runs the tests and prints only what failed plus a summary.
#   Scripts/test.sh core | app | ui [Class/testName …]
# Environment: DEVICE (simulator name)
cd "$(dirname "$0")/.."
part="${1:-core}"; shift
if [[ $part == core ]]; then
  swift test --package-path LentoCore 2>&1 | grep -E "✘|error:|Test run with"
  exit ${pipestatus[1]}
fi
target=LentoTests; [[ $part == ui ]] && target=LentoUITests
only=(); for name in "$@"; do only+=("-only-testing:$target/$name"); done; (( $#only )) || only=("-only-testing:$target")
result="build/results-$part.xcresult"; rm -rf "$result"
xcodebuild test-without-building -project Lento.xcodeproj -scheme Lento -destination "platform=iOS Simulator,name=${DEVICE:-iPhone 17}" -derivedDataPath build -resultBundlePath "$result" $only 2>&1 \
  | grep --line-buffered -E "✘|error:|Test run with|Executed [0-9]+ test|Test Case.*(passed|failed|skipped)|TEST EXECUTE" | sed -l "s|$PWD/||"
exit ${pipestatus[1]}
