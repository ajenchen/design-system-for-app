#!/bin/bash
# Builds the app, runs its UI tests in the simulator and leaves the recording in build/recordings. CI and a Mac use the
# same script. It works on the app that app-design-system.json in the current folder names. Needs Xcode 27.
#
#   npm run ios:record                             everything, on every device that the definitions ask for
#   npm run ios:record -- --only Tag,tag-hues      these components, flows and recordings, on iPhone
#   npm run ios:record -- --device ipad            iphone, ipad, duo (open), duo-folded or all; duo-half (half open) only
#                                                  records what --only names, such as layout-columns-duo-half
#   npm run ios:record -- --step build             only build; --step test records what an earlier step built
#
# Only what is recorded again is replaced. On a Mac it uses simulators of its own (their names start with "Recording"),
# because it changes their language, clock and battery. In CI it takes the ones that are there.
set -euo pipefail
app=$(jq -r .app app-design-system.json)
project=$(echo "$app"/*.xcodeproj)
scheme=$(basename "$project" .xcodeproj)
# The language and region of the app in the pictures.
language=$(jq -r '.language // "zh-Hant-TW"' app-design-system.json)
only=
device=
step=all
while [ $# -gt 0 ]; do
  case $1 in
    --only) only=$2 ;;
    --device) device=$2 ;;
    --step) step=$2 ;;
    *) echo "What is $1?" >&2; exit 1 ;;
  esac
  shift 2
done

build() {
  # The compile cache keeps what did not change, also when CI hands it from one run to the next.
  xcodebuild build-for-testing -project "$project" -scheme "$scheme" \
    -destination "generic/platform=iOS Simulator" -derivedDataPath build/ios \
    CODE_SIGNING_ALLOWED=NO COMPILATION_CACHE_ENABLE_CACHING=YES ARCHS=arm64 > build/build.log 2>&1 ||
    { grep -E "error:" build/build.log | sort -u; tail -20 build/build.log; exit 1; }
  grep -E "/(Sources|$scheme|${scheme}UITests)/.*warning:" build/build.log | sort -u || true
}
mkdir -p build
if [ "$step" = build ]; then
  build
  exit
fi
[ -n "$device" ] || device=$([ -n "$only" ] && echo iphone || echo all)
if [ "$device" = all ]; then
  others=$(find "$app/$scheme" \( -name '*.examples.json' -o -name '*.flow.json' \) -exec cat {} + |
    jq -rs '[.[] | .. | objects | .devices // empty | .[]] | unique - ["iphone"] | join(" ")')
  if [ "$step" = all ]; then
    date "+%T Building…"
    build
  fi
  for one in iphone $others; do
    echo "== $one"
    status=0
    bash "$0" --step test --device "$one" ${only:+--only "$only"} || status=$?
    # 3: this device has none of what --only names.
    [ $status = 0 ] || { [ $status = 3 ] && [ "$one" != iphone ]; } || failed=1
  done
  exit ${failed:-0}
fi

case $device in
  iphone) model="iPhone 18 Pro" ;;
  ipad) model="iPad Air 11-inch (M4)" ;;
  duo) model="iPhone Duo" hinge=180 ;;
  duo-half) model="iPhone Duo" hinge=110 ;;
  duo-folded) model="iPhone Duo" hinge=0 ;;
  *) echo "A device is iphone, ipad, duo, duo-half or duo-folded, not $device." >&2; exit 1 ;;
esac
# One iOS draws all pictures, the one that ios-version names. A Mac without it records with its newest and says so.
ios=$(cat "$(dirname "$0")/ios-version")
simulator() {
  xcrun simctl list devices available --json | jq -r --arg name "$1" --arg ios ".iOS-${ios//./-}" "[.devices | to_entries[] |
    .key as \$runtime | .value[] | select(.name == \$name) + {runtime: \$runtime}] |
    (map(select(.runtime | endswith(\$ios))) | last) // last // empty | $2"
}
udid=$(simulator "$model" .udid)
[ -n "$udid" ] ||
  { echo "There is no simulator called $model. Add it in Xcode: Window, Devices and Simulators." >&2; exit 1; }
[[ $(simulator "$model" .runtime) == *".iOS-${ios//./-}" ]] ||
  echo "This Mac has no $model with iOS $ios, which the library was measured with, so some pictures can differ. To get it: xcodebuild -downloadPlatform iOS -buildVersion $ios"
if [ -z "${CI:-}" ]; then
  own="Recording $model"
  udid=$(simulator "$own" .udid)
  # shellcheck disable=SC2046
  [ -n "$udid" ] || udid=$(xcrun simctl create "$own" $(simulator "$model" '"\(.deviceTypeIdentifier) \(.runtime)"'))
  keyboard=$(defaults read com.apple.iphonesimulator ConnectHardwareKeyboard 2> /dev/null || true)
  leave() {
    case $keyboard in
      0) ;;
      1) defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool true ;;
      *) defaults delete com.apple.iphonesimulator ConnectHardwareKeyboard || true ;;
    esac
    xcrun simctl shutdown "$udid" || true
  }
  trap leave EXIT
fi
# An iPhone Duo is folded when it starts.
[ "$device" != duo-folded ] || xcrun simctl shutdown "$udid" 2> /dev/null || true

# The on-screen keyboard is part of what people see.
defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool false
# The parts of a screen that belong to the system (sharing, choosing photos, asking for permission) speak the language
# of the phone, not of the app. It is read when the phone starts.
if xcrun simctl list devices | grep "$udid" | grep -q Shutdown; then
  settings=~/Library/Developer/CoreSimulator/Devices/$udid/data/Library/Preferences
  mkdir -p "$settings"
  defaults write "$settings/.GlobalPreferences.plist" AppleLanguages -array "$language" en
  defaults write "$settings/.GlobalPreferences.plist" AppleLocale "${language%%-*}_${language##*-}"
fi
xcrun simctl boot "$udid" 2>/dev/null || true

# The first start of a simulator takes minutes, so build in the meantime.
if [ "$step" = all ]; then
  date "+%T Building…"
  build
fi

date "+%T Waiting for the simulator…"
xcrun simctl bootstatus "$udid" -b | while read -r line; do echo "$(date +%T) $line"; done > build/boot.log
xcrun simctl spawn "$udid" defaults write com.apple.keyboard.preferences DidShowContinuousPathIntroduction -bool true
[[ $device != duo* ]] || bash "$(dirname "$0")/add-photos.sh" "$udid" || echo "The library got no photos."
# iPad also shows the date: the day on which the examples take place. Which form of a date is accepted depends on Xcode.
zone=$(date +%z)
for time in "2027-03-08T09:41:00.000${zone:0:3}:${zone:3}" "2027-03-08T09:41:00$zone" 2027-03-08T09:41:00.000Z 9:41; do
  xcrun simctl status_bar "$udid" override --time "$time" --dataNetwork wifi --wifiBars 3 --cellularBars 4 \
    --batteryState discharging --batteryLevel 100 2> build/status-bar.log && break
done
echo "The status bar shows $time"

if [ -n "${hinge:-}" ]; then
  # The phone only changes the display while an app is open.
  xcrun -sdk iphonesimulator clang -arch arm64 -mios-simulator-version-min=26.0 -fobjc-arc -o build/hinge \
    "$(dirname "$0")/hinge.m" -framework Foundation -framework CoreMotion -framework IOKit
  codesign --force --sign - build/hinge 2> build/codesign.log
  # One that has just started is folded already.
  if [ "$hinge" != 0 ]; then
    xcrun simctl launch "$udid" com.apple.Preferences > /dev/null
    sleep 5
    xcrun simctl spawn "$udid" "$PWD/build/hinge" $hinge
    sleep 5
  fi
  # A test that folds the phone, opens it or turns it leaves in a file what to do, and goes on when the file is gone.
  rm -f build/hinge-next
  while kill -0 $$ 2> /dev/null; do
    sleep 0.3
    [ -f build/hinge-next ] || continue
    begun=$SECONDS
    echo "$(date +%T) $(cat build/hinge-next)"
    xcrun simctl spawn "$udid" "$PWD/build/hinge" "$(cat build/hinge-next)" || true
    # Usually a second or two. Twice it took more than a minute, and nothing said what kept the Mac busy.
    [ $((SECONDS - begun)) -lt 20 ] || { echo "It took $((SECONDS - begun)) s. $(uptime)"; ps -Ao %cpu,comm -r | sed -n 2,7p; }
    rm -f build/hinge-next
  done > build/hinge.log 2>&1 < /dev/null &
fi

# Only for a trial. What is true once per phone needs a new phone each time: a copy of one that has the app and was never
# shaken starts in less time than a new one.
if [ -n "$only" ]; then
  tests() {
    TEST_RUNNER_TRIAL=$2 TEST_RUNNER_RECORDING_DIR="$PWD/build/recordings" TEST_RUNNER_RECORDING_DEFINITIONS="$PWD/$app/$scheme" \
      TEST_RUNNER_RECORDING_DEVICE=iphone TEST_RUNNER_RECORDING_LANGUAGE=$language \
      xcodebuild test-without-building -xctestrun "$(ls build/ios/Build/Products/*.xctestrun)" -destination "platform=iOS Simulator,id=$1" \
      "-only-testing:CatalogUITests/UndoTests/$3" -resultBundlePath "build/$SECONDS.xcresult" > "build/test-${2%% *}.log" 2>&1 || true
    grep -hE "SHAKE RESULT|error:" "build/test-${2%% *}.log" | sort -u | cut -c1-300 || true
  }
  # What a phone remembers, as text.
  remembers() {
    (cd ~/Library/Developer/CoreSimulator/Devices/"$1"/data &&
      find Library/Preferences Containers -path "*Preferences*" -name "*.plist" 2> /dev/null | sort |
      while read -r one; do plutil -p "$one" 2> /dev/null | sed "s|^|$(basename "$one"): |"; done) || true
  }
  mkdir -p build/recordings
  # Brings the app onto the phone, and shakes nothing.
  tests "$udid" "00" testFirstShake
  xcrun simctl shutdown "$udid"
  remembers "$udid" > build/remembers-00.txt
  number=0
  round() {
    [ $SECONDS -lt 1800 ] || { echo "No time for: $*"; return 0; }
    number=$((number + 1))
    local name; name=$(printf %02d $number)
    if [ "$1" = again ]; then shift; else
      [ -z "${phone:-}" ] || xcrun simctl delete "$phone"
      phone=$(xcrun simctl clone "$udid" "Trial $name")
    fi
    xcrun simctl boot "$phone"
    xcrun simctl bootstatus "$phone" -b > /dev/null
    date "+%T $name: $*, after ${SECONDS}s"
    tests "$phone" "$name $*" testFirstShake
    sleep 3
    xcrun simctl shutdown "$phone"
    remembers "$phone" > "build/remembers-$name.txt"
    diff build/remembers-00.txt "build/remembers-$name.txt" > "build/remembers-$name.log" || true
    grep -iE "^[<>].*(didshow|tutorial|undo|gesture|intro|shake)" "build/remembers-$name.log" | sort -u | head -12 || true
  }
  if [[ ,$only, == *,undo-sheet,* ]]; then
    round plain waits; round own waits; round sheet waits; round plain once; round own waits; round list waits
    round again list waits; round plain waits; round own waits; round sheet waits; round list waits; round own waits
  else
    round list waits; round again list waits; round list once; round plain waits; round again plain waits; round list waits
    round again list waits; round own waits; round list waits; round sheet waits; round plain waits; round list once
  fi
  exit 0
fi

date "+%T Recording…"
export TEST_RUNNER_RECORDING_DIR="$PWD/build/recordings" TEST_RUNNER_RECORDING_DEFINITIONS="$PWD/$app/$scheme"
export TEST_RUNNER_RECORDING_DEVICE=$device TEST_RUNNER_RECORDING_LANGUAGE=$language
[ -z "$only" ] || export TEST_RUNNER_RECORDING_ONLY=$only
# The file of `npm run ios:handoff` has brought the list, because that Mac needs no Node.
[ ! -f build/states-to-take.json ] || node() { cat build/states-to-take.json; }
node "$(dirname "$0")/states.mjs" --plan > build/states.json
export TEST_RUNNER_RECORDING_STATES="$PWD/build/states.json"
run_tests() {
  rm -rf build/result.xcresult build/stuck-*.log
  xcodebuild test-without-building -xctestrun "$(ls build/ios/Build/Products/*.xctestrun)" \
    -destination "platform=iOS Simulator,id=$udid" -resultBundlePath build/result.xcresult \
    > build/test.log 2>&1 &
  tests=$!
  local stuck=0
  # A question to a phone that has stopped answering ends by itself after about ten minutes. Longer than that, nothing
  # more comes, and whoever waits for it would never hear why.
  while kill -0 $tests 2> /dev/null; do
    sleep 2
    # An app that has stopped answering looks in the log like a field without a keyboard. Only what it is busy with says why.
    if [ $stuck -lt 3 ] && [ $(($(date +%s) - $(stat -f %m build/test.log))) -gt 25 ] && pid=$(pgrep -nx "$scheme"); then
      stuck=$((stuck + 1))
      sample "$pid" 3 -file "build/stuck-$stuck.log" > /dev/null 2>&1 || true
      sleep 20
    fi
    [ -n "$(find build/test.log -mmin +15)" ] || continue
    date "+%T Nothing has happened for 15 minutes, so this stops here: $(grep -E "^(going|recorded) |Test Case .*started" build/test.log | tail -1)"
    kill $tests
    break
  done
  wait $tests
}
if ! run_tests; then
  failed=1
  # Now and then the program that runs the tests does not start. No test has run then, so this says nothing about the app.
  if grep -q "never finished bootstrapping" build/test.log && ! grep -q "Test Case .*started" build/test.log; then
    date "+%T The test runner did not start. Once more…"
    ! run_tests || failed=
  fi
  # A screen that stops answering ends the test, and with it every example that comes after it. On a busy Mac the first
  # start of the app can take longer than Xcode waits. A walk through an app of Apple is a test of its own.
  left=
  for name in ${only//,/ }; do
    [ -n "$(find "build/recordings/$name" -name "*.png" -newer build/status-bar.log 2> /dev/null)" ] ||
      [[ $name == system-screens-* ]] || grep -q "^recorded $name " build/test.log || left+=${left:+,}$name
  done
  late="while launching application via Xcode" isLate=
  if grep -q "$late" build/test.log && [ -z "$(grep "error: -\[" build/test.log | grep -v "$late")" ]; then isLate=1; fi
  if [ -n "$failed" ] && [ -n "$left" ] && { [ "$left" != "$only" ] || [ -n "$isLate" ]; }; then
    date "+%T These have no picture, so they get a test of their own: $left"
    mv build/test.log build/test-first.log
    TEST_RUNNER_RECORDING_ONLY=$left run_tests || true
    # Nothing else was wrong the first time, so nothing is when every test that failed has passed now.
    named() { sed -nE "s/^Test Case '(.*)' $1 .*/\1/p" "$2" | sort -u; }
    [ -z "$isLate" ] || [ -n "$(comm -23 <(named failed build/test-first.log) <(named passed build/test.log))" ] || failed=
    cat build/test.log >> build/test-first.log
    mv build/test-first.log build/test.log
  fi
fi
grep -E "error:|Test Case .*(passed|failed)|^recorded " build/test.log | sort -u || true
# Only the report that macOS writes about a crash says why the app was gone. The start of this run is as old as status-bar.log.
if [ -n "${failed:-}" ]; then
  awk '/^going /{last=$0} / Crash: |is not running|The app crashed/{print "The app was gone after: " last}' build/test.log | uniq
  number=0
  while IFS= read -r crash; do
    number=$((number + 1))
    cp "$crash" "build/crash-$number.log"
    jq -rs '.[1] | .usedImages as $images | "It crashed: \(.exception.type // "?") \(.termination.indicator // "")",
      (.asi // {} | .[][]), (.exceptionReason.composed_message? // empty),
      ((.lastExceptionBacktrace // .threads[.faultingThread // 0].frames)[:30][] |
        "  \($images[.imageIndex].name // "?")  \(.symbol // .imageOffset)  \(.sourceFile // ""):\(.sourceLine // "")")
      ' "build/crash-$number.log" || cat "build/crash-$number.log"
  done < <(find ~/Library/Logs/DiagnosticReports -name "$scheme*.ips" -newer build/status-bar.log 2> /dev/null | sort)
  # A page that lays itself out again and again stops answering. UIKit names the view and what it depends on.
  if [ $number -gt 0 ] || [ -f build/stuck-1.log ]; then
    xcrun simctl spawn "$udid" log show --last 1h --style compact \
      --predicate "process == \"$scheme\" AND eventMessage CONTAINS[c] \"feedback loop\"" > build/loops.log 2>&1 || true
    grep -i "loop detected" build/loops.log | cut -c1-1500 | head -3 || true
  fi
  if [ $number = 0 ] && grep -qE "is not running|The app crashed" build/test.log; then
    echo "The app was gone, but there is no crash report. The last it said:"
    xcrun simctl spawn "$udid" log show --last 5m --style compact --predicate "process == \"$scheme\"" | tail -40 || true
  fi
fi
[ -z "${failed:-}" ] || { echo "The UI tests failed. Details: build/result.xcresult" >&2; exit 1; }
grep -q "^recorded " build/test.log || { echo "Nothing is recorded on $device${only:+ that is called $only}." >&2; exit 3; }
