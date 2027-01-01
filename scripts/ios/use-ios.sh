#!/bin/bash
# use-ios.sh [xcode]: every Mac of GitHub compiles and records with the iOS that .ios-version names. Those Macs have several
# versions of Xcode, and not every simulator in each; without this one recording would be drawn by two versions of iOS.
# With `xcode` only the compiler, without the simulators.
set -euo pipefail
version=$(cat "$(dirname "$0")/.ios-version")
xcode=$(find /Applications -maxdepth 1 -name "Xcode_$version*.app" | sort | head -1)
[ -n "$xcode" ] || { echo "::error::This Mac has no Xcode $version: $(ls -d /Applications/Xcode*)" >&2; exit 1; }
sudo xcode-select -s "$xcode"
xcodebuild -version
[ "${1:-}" != xcode ] || exit 0
runtime=com.apple.CoreSimulator.SimRuntime.iOS-${version//./-}
has() { xcrun simctl list "$@" --json; }
has runtimes | jq -e --arg one "$runtime" 'any(.runtimes[]; .identifier == $one and .isAvailable)' > /dev/null ||
  sudo xcodebuild -downloadPlatform iOS -buildVersion "$version" | tr '\r' '\n' | grep -vE '\([0-9.]+%\)|[0-9]%' || true
sed -nE 's/^  [a-z-]+\) model="([^"]+)".*/\1/p' "$(dirname "$0")/record.sh" | sort -u | while read -r model; do
  has devices available | jq -e --arg one "$runtime" --arg name "$model" 'any(.devices[$one][]?; .name == $name)' > /dev/null ||
    xcrun simctl create "$model" "$model" "$runtime"
done
