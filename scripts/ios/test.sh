#!/bin/bash
# Runs the tests of the library that need no picture: what its parts do, in every order, on one simulator. What fails is
# told with the fewest steps that still do it. Needs Xcode 27.
set -uo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build
xcodebuild test -project Tests/Tests.xcodeproj -scheme Tests -derivedDataPath build/tests \
  -destination "platform=iOS Simulator,name=iPhone 18 Pro,OS=$(cat scripts/ios/ios-version)" > build/test.log 2>&1
status=$?
grep -E "error:|^RICHTEXT (FOUND|iOS asks|[0-9]+ runs)|^Test Case|Restarting after" build/test.log | sort -u
grep -a '^WAYS' build/test.log
# What came last says where the app stopped.
[ $status = 0 ] || tail -60 build/test.log
exit $status
