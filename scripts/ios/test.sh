#!/bin/bash
# Runs the tests of the library that need no picture: what its parts do, in every order, on one simulator. What fails is
# told with the fewest steps that still do it. Needs Xcode 27.
set -uo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build
of=(-project Tests/Tests.xcodeproj -scheme Tests -derivedDataPath build/tests)
model="${MODEL:-iPhone 18 Pro}"
# A build needs no simulator, and a Mac of GitHub may have to download that one first.
xcodebuild build-for-testing "${of[@]}" -destination "generic/platform=iOS Simulator" ARCHS=arm64 \
  COMPILER_INDEX_STORE_ENABLE=NO > build/test-build.log 2>&1 &
building=$!
[ -z "${CI:-}" ] || { scripts/ios/use-ios.sh; xcrun simctl boot "$model" || true; date "+%T The simulator is there"; }
wait $building || { grep -E "error:" build/test-build.log | sort -u; tail -20 build/test-build.log; exit 1; }
date "+%T Built"
# shellcheck disable=SC2086
xcodebuild test-without-building "${of[@]}" -collect-test-diagnostics never ${ONLY:-} \
  -destination "platform=iOS Simulator,name=$model,OS=$(cat scripts/ios/ios-version)" > build/test.log 2>&1
status=$?
date "+%T Tested"
grep -a "^WAYS" build/test.log
grep -E "error:|^RICHTEXT (FOUND|WAY|OURS|LOG|PLAIN|TIME|[0-9]+ runs)|^Test Case|Restarting after" build/test.log
# What came last says where the app stopped.
[ $status = 0 ] || { grep ^RICHTEXT build/test.log | tail -20; tail -20 build/test.log; }
exit $status
