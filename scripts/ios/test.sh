#!/bin/bash
# test.sh [what xcodebuild shall test]: runs the tests of the library that need no picture: what its parts do, in every order,
# on one simulator. Needs Xcode 27. Each test is told as soon as it ends, so that the log of a job that was cut off says where.
set -uo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build
of=(-project Tests/Tests.xcodeproj -scheme Tests -derivedDataPath build/tests)
model="iPhone 18 Pro"
# A build needs no simulator, and a Mac of GitHub may have to download that one first.
xcodebuild build-for-testing "${of[@]}" -destination "generic/platform=iOS Simulator" ARCHS=arm64 \
  COMPILER_INDEX_STORE_ENABLE=NO > build/test-build.log 2>&1 &
building=$!
[ -z "${CI:-}" ] || { scripts/ios/use-ios.sh; xcrun simctl boot "$model" || true; date "+%T The simulator is there"; }
wait $building || { grep -E "error:" build/test-build.log | sort -u; tail -20 build/test-build.log; exit 1; }
date "+%T Built"
# Trial, not for the work branch: first what iOS does, without and with Bold Text on the phone, then the test without the
# correction, and then all orders.
mkdir -p build/trial
( while sleep 0.3; do for wish in /tmp/richtext-shoot-*; do [ -e "$wish" ] || continue
    xcrun simctl io booted screenshot "build/trial/$(cat /tmp/richtext-round)-${wish##*shoot-}.png" > /dev/null 2>&1; rm -f "$wish"; done; done ) &
shooting=$!
run() {
  echo "$1" > /tmp/richtext-round; echo "== $1"; shift
  xcodebuild test-without-building "${of[@]}" "$@" -collect-test-diagnostics never \
    -destination "platform=iOS Simulator,name=$model,OS=$(cat scripts/ios/ios-version)" 2>&1 | tee -a build/test.log |
    grep --line-buffered -aE "^BOLD|error:|^Test Case.*(passed|failed)|Restarting after"
  return "${PIPESTATUS[0]}"
}
T=-only-testing:LibraryTests/RichTextTests
trial=("$T/testTrialFonts" "$T/testTrialIOSAlone" "$T/testTrialEditor")
xcrun simctl ui booted 2>&1 | grep -i bold
run off "${trial[@]}"
xcrun simctl spawn booted defaults write com.apple.Accessibility EnhancedTextLegibilityEnabled -bool true
xcrun simctl terminate booted dev.example.host 2> /dev/null
run on "${trial[@]}"
xcrun simctl spawn booted defaults write com.apple.Accessibility EnhancedTextLegibilityEnabled -bool false
echo 1 > /tmp/richtext-way
run without "$T/testBoldTextOfThePhoneIsNotKept"
rm -f /tmp/richtext-way
run with "$T/testBoldTextOfThePhoneIsNotKept"
skip=(); for one in "${trial[@]}" "$T/testBoldTextOfThePhoneIsNotKept"; do skip+=("${one/only-testing/skip-testing}"); done
run all "$T" "${skip[@]}"
status=$?
kill "$shooting"
date "+%T Tested"
exit "$status"
