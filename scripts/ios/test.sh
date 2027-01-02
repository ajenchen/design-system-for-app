#!/bin/bash
# test.sh [what xcodebuild shall test]: runs the tests of the library that need no picture: what its parts do, in every order,
# on one simulator. Needs Xcode 27.1 or later. Each test is told as soon as it ends, so that the log of a job that was cut off says where.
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
n=${LOAD:-0}; while [ "$n" -gt 0 ]; do yes > /dev/null & n=$((n - 1)); done
xcodebuild test-without-building "${of[@]}" "$@" -collect-test-diagnostics never \
  -destination "platform=iOS Simulator,name=$model,OS=$(cat scripts/ios/ios-version)" 2>&1 | tee build/test.log |
  grep --line-buffered -E "error:|^Test Case.*(passed|failed)|Restarting after|TIMES"
status=${PIPESTATUS[0]}
date "+%T Tested"
pkill yes || true
exit "$status"
