#!/bin/bash
# Runs the tests of the library that need no picture: what its parts do, in every order, on one simulator. Needs
# Xcode 27.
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
xcodebuild test-without-building "${of[@]}" -collect-test-diagnostics never \
  -only-testing:LibraryTests/TrialTests \
  -only-testing:LibraryTests/RelativeRangeTests/testAColumnThatStandsLeavesTheOthersAlone \
  -only-testing:LibraryTests/RelativeRangeTests/testTheEarlierDayIsTheStart \
  -only-testing:LibraryTests/RelativeDatePickerTests/testEveryDayAroundAnother \
  -only-testing:LibraryTests/RelativeDatePickerTests/testMonthsAndYearsOfAnotherLength \
  -only-testing:LibraryTests/DrawnTests/testNameOnAPhotoCanBeReadWithIncreasedContrast \
  -only-testing:LibraryTests/CommentTests/testTimeStaysWhenTheCommentArrives \
  -only-testing:LibraryTests/CommentTests/testThreadStandsWhereTheCardsOfItsPageDo \
  -only-testing:LibraryTests/ColumnMarginsTests/testListInFrontOfAnotherHasItsOwnMargins \
  -only-testing:LibraryTests/SheetTests/testEveryPageAsksWhileSomebodySearches \
  -only-testing:LibraryTests/PageTests/testLargeTitleIsSmallOnAPhoneHeldSideways \
  -destination "platform=iOS Simulator,name=$model,OS=$(cat scripts/ios/ios-version)" > build/test.log 2>&1
status=$?
date "+%T Tested"
grep -E "error:|^Test Case.*(passed|failed)|Restarting after|^(INSIDE|LARGE) " build/test.log
exit $status
