#!/bin/bash
# The half of a recording that only a Mac can do: builds the app in this folder once, records the flows that
# build/to-record.json names and writes down which code each of them shows. It needs macOS and Xcode 27.1 or later with the simulators of iOS 27, and nothing else: no
# Node, no Homebrew, no network. record.mjs writes the list and starts it, or packs all of it for another Mac:
#
#   on-mac.sh          here, for npm run ios:record
#   on-mac.sh --pack   in the file of npm run ios:handoff: does it for each app, and packs what came out, and what Xcode said,
#                      for the way back. RECORD_DEVICE=ipad: only that device, when every Mac of several does one.
#                      RECORD_SECONDS=3000: no longer than that. What is finished by then goes back
#
# check-on-mac.mjs checks what it says about a Mac that misses something, and what goes back.
set -euo pipefail
tools=$(cd "$(dirname "$0")" && pwd)
wanted=27
list=build/to-record.json
page=https://developer.apple.com/documentation/xcode/downloading-and-installing-additional-xcode-components

stop() {
  echo "$1" >&2
  exit 1
}
simulators() { xcrun simctl list "$@" --json; }

# The one thing that is missing, or the simulators that still have to be made.
prepare() {
  [ "$(uname)" = Darwin ] || stop "Recording needs a Mac with Xcode $wanted."
  version=$(xcodebuild -version 2> /dev/null | sed -nE 's/^Xcode ([0-9]+).*/\1/p' || true)
  [ -n "$version" ] || stop "Xcode $wanted is missing, or not chosen: sudo xcode-select -s /Applications/Xcode.app"
  [ "$version" -ge $wanted ] || stop "This is Xcode $version, and recording needs $wanted. When both are installed, choose it: sudo xcode-select -s /Applications/<Xcode $wanted>.app"
  runtimes=$(simulators runtimes 2> /dev/null) || stop "Xcode has not been set up on this Mac yet: sudo xcodebuild -license accept && xcodebuild -runFirstLaunch"
  runtimes=$(jq --argjson wanted $wanted '[.runtimes[] | select(.platform == "iOS" and .isAvailable and (.version | split(".")[0] | tonumber) >= $wanted)]' <<< "$runtimes")
  [ "$runtimes" != "[]" ] || stop "The simulators of iOS $wanted are missing: xcodebuild -downloadPlatform iOS. A Mac without internet gets them from a file: xcodebuild -importPlatform <file.dmg> ($page)"
  there=$(simulators devices available | jq -r '.devices[][].name')
  for device in $devices; do
    model=$(model_of "$device")
    ! grep -qxF "$model" <<< "$there" || continue
    # Not every version of iOS runs on every model.
    runtime=$(jq -r --arg model "$model" '[.[] | select(any(.supportedDeviceTypes[]; .name == $model))] | last | .identifier // empty' <<< "$runtimes")
    [ -n "$runtime" ] || stop "The simulators here have no $model. Those of a newer Xcode have it. The iPhone Duo came with Xcode 27.1."
    xcrun simctl create "$model" "$model" "$runtime" > /dev/null || stop "Xcode could not make a simulator $model."
    there+=$'\n'$model
  done
}

# record.sh says which simulator stands for a device.
model_of() { sed -nE "s/^  $1\) model=\"([^\"]+)\".*/\1/p" "$tools/record.sh"; }
names_on() { jq -r --arg device "$1" '[.[] | select(.device == $device).name] | join(",")' "$list"; }

record() {
  # In the order of the list, so the iPhone comes first.
  devices=$(jq -r 'reduce .[].device as $one ([]; if index($one) then . else . + [$one] end) | .[]' "$list")
  prepare
  # A Mac that falls asleep stops recording. Its output goes nowhere, because tee below would wait for its end.
  caffeinate -dims -w $$ > /dev/null 2>&1 &
  # When the time is up, it stops whatever record.sh is doing. What is finished counts, as when a flow fails.
  while [ -n "${RECORD_UNTIL:-}" ] && kill -0 $$ 2> /dev/null; do
    sleep 1
    [ "$(date +%s)" -ge "$RECORD_UNTIL" ] && recorder=$(pgrep -P $$ -f /record.sh) || continue
    echo "The time is up."
    # shellcheck disable=SC2046
    kill "$recorder" $(pgrep -P "$recorder") || true
  done &
  # Whoever repairs something in Xcode here has to do it in the repository as well. Until then the pictures show other code.
  repaired=
  if [ -f build/sources.sha256 ]; then
    repaired=$(shasum -a 256 --check --quiet build/sources.sha256 2> /dev/null | sed 's/: FAILED.*//' || true)
    [ -z "$repaired" ] || printf 'Changed on this Mac, so change it in the repository too:\n%s\n' "$repaired"
  fi
  start=$SECONDS
  echo "Building, which takes some minutes. Then $(jq -r '[.[].name] | join(", ")' "$list")"
  bash "$tools/record.sh" --step build || return 1
  echo "Built in $((SECONDS - start)) seconds"
  failed=
  mkdir -p build/recordings
  for device in $devices; do
    start=$SECONDS
    names=$(names_on "$device")
    touch build/begun
    if ! bash "$tools/record.sh" --step test --device "$device" --only "$names"; then
      # On a slow Mac Xcode now and then gives up before the app is there. An app that really hangs does so again.
      if ! grep -qs "^recorded " build/test.log && grep -qs "Timed out while launching application" build/test.log; then
        echo "Xcode gave up while it started the app. Once more…"
        bash "$tools/record.sh" --step test --device "$device" --only "$names" || failed=1
      else
        failed=1
      fi
    fi
    # What is finished counts, also when another flow fails.
    finished=()
    for name in ${names//,/ }; do
      [ ! build/recordings/"$name"/recording.json -nt build/begun ] || finished+=("$name")
    done
    if [ -z "$repaired" ] && [ ${#finished[@]} -gt 0 ]; then
      [ -f build/recordings/sources.json ] || echo '{}' > build/recordings/sources.json
      jq --slurpfile list "$list" '. + ($list[0] | map(select(.name | IN($ARGS.positional[])) | {(.name): {all}}) | add)' \
        build/recordings/sources.json --args "${finished[@]}" > build/sources.json
      mv build/sources.json build/recordings/sources.json
    fi
    # Every phone that stays on takes memory from the next one. On a Mac of somebody record.sh switches its own off.
    [ -z "${CI:-}" ] || xcrun simctl shutdown all
    echo "$(model_of "$device"): ${#finished[@]} of $(tr ',' '\n' <<< "$names" | wc -l | tr -d ' ') in $((SECONDS - start)) seconds"
  done
  [ -z "$failed" ]
}

if [ "${1:-}" != --pack ]; then
  record
  exit
fi

[ -z "${RECORD_SECONDS:-}" ] || export RECORD_UNTIL=$(($(date +%s) + RECORD_SECONDS))
status=0
lists=$(find apps -maxdepth 4 -path "*/$list" | sort)
back=$(dirname "$PWD")/$(basename "$PWD")-from-mac.tgz
made=()
for one in $lists; do
  app=${one%"/$list"}
  if [ -n "${RECORD_DEVICE:-}" ]; then
    jq --arg device "$RECORD_DEVICE" 'map(select(.device == $device))' "$one" > "$one.new"
    mv "$one.new" "$one"
    [ "$(jq length "$one")" != 0 ] || continue
  fi
  [ "$lists" = "$one" ] || printf '\n== %s\n' "$app"
  rm -rf "$app/build/logs"
  mkdir -p "$app/build/logs" "$app/build/recordings"
  { (cd "$app" && bash "$tools/on-mac.sh") && echo "Everything is recorded." || { echo "Not everything worked."; false; }; } 2>&1 |
    tee "$app/build/said.txt" || status=1
  # Without the folder of this Mac, so that a line about an error leads to the file in the repository.
  sed "s|$PWD/||g" "$app/build/said.txt" > "$app/build/logs/said.txt"
  cp "$app"/build/*.log "$app/build/logs/" 2> /dev/null || true
  made+=("$app/build/logs" "$app/build/recordings")
done
[ ${#made[@]} != 0 ] || stop "No flow is recorded on ${RECORD_DEVICE:-any device}."
# Without the variable macOS adds a file for every file.
COPYFILE_DISABLE=1 tar -czf "$back" "${made[@]}"
echo
echo "Take this file back: $back"
echo "In the repository there: npm run ios:import -- $(basename "$back")"
exit $status
