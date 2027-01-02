#!/bin/bash
# Lists every compile error of the library, the catalog app, the app that a new product starts with and their tests in about
# a minute, without a simulator.
# A build stops at the first module that fails; this keeps going, so one run shows everything. Needs Xcode 27.1 or later.
set -uo pipefail
cd "$(dirname "$0")/../.."
command -v xcrun > /dev/null || { echo "There is no Xcode here, so nothing was checked." >&2; exit 1; }
out=build/typecheck
rm -rf "$out" && mkdir -p "$out"
platform=$(xcrun --sdk iphonesimulator --show-sdk-platform-path)
swift=(xcrun --sdk iphonesimulator swiftc -target arm64-apple-ios26.0-simulator -swift-version 6 -Onone -D DEBUG
  -parse-as-library -I "$out" -F "$platform/Developer/Library/Frameworks" -I "$platform/Developer/usr/lib")
module() {
  local name=$1
  shift
  "${swift[@]}" -module-name "$name" -emit-module -emit-module-path "$out/$name.swiftmodule" \
    -enable-testing -Xfrontend -experimental-allow-module-with-compiler-errors "$@" 2>> "$out/log.txt"
}
files() { find "$@" -name '*.swift'; }

# Xcode writes this for a package with resources.
printf 'import Foundation\nextension Bundle { static let module = Bundle.main }\n' > "$out/Bundle.swift"
module SpecRecorder $(files Sources/SpecRecorder)
module SpecRecorderTesting $(files Sources/SpecRecorderTesting)
module AppDesignSystem $(files Sources/AppDesignSystem) "$out/Bundle.swift"
waiting=()
for folder in Catalog/Catalog{,UITests} packaging/template/apps/starter/Starter{,UITests}; do
  name=$(basename "$folder")
  "${swift[@]}" -module-name "$name" -typecheck $(files "$folder") 2> "$out/log-$name.txt" &
  waiting+=($!)
done
for one in "${waiting[@]}"; do wait "$one" || failed=1; done
cat "$out"/log-*.txt >> "$out/log.txt"
sed "s|$PWD/||" "$out/log.txt" | grep -E '^[A-Za-z].*: (error|warning):' | sort -u
if grep -q 'error:' "$out/log.txt"; then
  echo "$(grep -cE '^[^ ].*: error:' "$out/log.txt") errors"
  exit 1
fi
# A compiler that did not run writes no error of its own.
[ -z "${failed:-}" ] || { tail -5 "$out/log.txt" >&2; echo "The compiler stopped, so nothing is proved." >&2; exit 1; }
echo "Everything compiles."
