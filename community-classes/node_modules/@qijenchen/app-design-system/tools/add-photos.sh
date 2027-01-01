#!/bin/bash
# Puts painted photos into the library of a simulator that is running, unless it has some. The app Photos fills the
# library of the other simulators when it opens, and the iPhone Duo of Xcode 27 does not have that app. Only somebody who
# chooses a photo sees them, so a change here makes no other recording out of date (plan-recordings.mjs).
#
#   bash scripts/ios/add-photos.sh <udid>
set -euo pipefail
udid=$1
there=$(find ~/Library/Developer/CoreSimulator/Devices/"$udid"/data/Media/DCIM -type f 2> /dev/null | wc -l || true)
if [ "$there" -gt 0 ]; then
  echo "The library has photos."
  exit
fi
rm -rf build/photos
mkdir -p build/photos
xcrun swift "$(dirname "$0")/paint-photos.swift" build/photos
xcrun simctl addmedia "$udid" build/photos/*.jpg
echo "The library got $(find build/photos -name '*.jpg' | wc -l | tr -d ' ') painted photos."
