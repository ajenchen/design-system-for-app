#!/bin/bash
# Proves on a Mac of GitHub that the file of `npm run ios:handoff` is all that a Mac needs: without any network, and without
# Node, npm and Homebrew, its one command builds the app, records it and packs the file for the way back. The command is taken from
# what `npm run ios:record` sends to GitHub, so that is proved with it. With the packed
# Storybook it also proves that a Mac without Node shows that, and builds the app the way it goes to the store. Neither
# depends on what was recorded, so of several Macs only one gets the Storybook.
#
#   bash scripts/ios/check-handoff.sh <product-for-mac.tgz> <folder for the file that goes back> [<packed Storybook.tgz>]
#
# It changes the firewall of this computer for as long as it runs, so it is only for a computer that nobody needs.
set -euo pipefail
[ "${CI:-}" = true ] || { echo "This cuts the network of the whole computer. It is for CI." >&2; exit 1; }
given=$(realpath "$1")
mkdir -p "$2" && back=$(realpath "$2")
storybook=${3:+$(realpath "$3")}
work=$(realpath "$(mktemp -d)")
cd "$work"

# Nothing gets out. Only what GitHub itself runs on this Mac keeps its connections, because GitHub gives a job up that is
# silent for minutes: its runner, and the programs that are connected now and are no part of macOS. Names can still be asked for, and
# nobody answers behind them.
cat > pf.conf << 'END'
set skip on lo0
table <github> persist
pass out quick proto udp to any port { 53 67 }
pass out quick proto tcp to <github> no state
block drop out quick all
END
connected() { sudo lsof -nP -a -iTCP "$@" 2> /dev/null | grep -v -e '->127.0.0.1:' -e '->\[::1\]:' | grep -e '->' || true; }
of_github() {
  { connected | awk '{print $2}'; pgrep -f 'Runner\.(Listener|Worker)' || true; } | sort -u | while read -r pid; do
    program=$(ps -o comm= -p "$pid" || true)
    case $program in '' | /System/* | /usr/* | /sbin/* | /Applications/*) ;; *) echo "$pid $program" ;; esac
  done
}
let_github() {
  connected -p "$pids" | sed -nE 's/.*->\[?([0-9a-f.:]+)\]?:[0-9]+ .*/\1/p' | sort -u |
    while read -r address; do sudo pfctl -q -t github -T add "$address" 2> /dev/null || true; done
}
network_back() {
  addresses=$(sudo pfctl -q -t github -T show 2> /dev/null | tr -s ' \n' ' ' || true)
  sudo pfctl -d 2> /dev/null || true
  [ -z "${follower:-}" ] || kill "$follower" 2> /dev/null || true
  follower=
}
trap 'cd "$work"; network_back; cp ./*/apps/*/build/*.log "$back" 2> /dev/null || true' EXIT
outside=(https://registry.npmjs.org/ https://developer.apple.com/ https://github.com/ https://1.1.1.1/)
reached() { for address in "${outside[@]}"; do ! curl -sS -o /dev/null --connect-timeout 5 --max-time 20 "$address" 2> /dev/null || echo "$address"; done; }

echo "== The network is really gone"
before=$(reached)
[ "$(wc -l <<< "$before" | tr -d ' ')" = ${#outside[@]} ] || { echo "Only these can be reached before, so this proves nothing: $before" >&2; exit 1; }
programs=$(of_github)
echo "Connected for GitHub: $programs"
pids=$(cut -d ' ' -f 1 <<< "$programs" | paste -s -d , -)
[ -n "$pids" ] || { echo "Nothing is connected, so GitHub would lose this job." >&2; exit 1; }
sudo pfctl -q -f pf.conf
let_github
sudo pfctl -E 2> /dev/null
while sleep 1; do let_github; done > /dev/null 2>&1 &
follower=$!
after=$(reached)
[ -z "$after" ] || { echo "These can still be reached, so this proves nothing: $after" >&2; exit 1; }
printf 'Before: %s\nNow: nothing\n' "$(tr '\n' ' ' <<< "$before")"

echo "== What this Mac has"
[ -z "${DEVELOPER_DIR:-}" ] || sudo xcode-select -s "$DEVELOPER_DIR"
bare() { env -i HOME="$HOME" USER="$(id -un)" LOGNAME="$(id -un)" TMPDIR="$TMPDIR" PATH=/usr/bin:/bin:/usr/sbin:/sbin "$@"; }
if bare bash -c 'command -v node npm brew'; then echo "It has more than macOS and Xcode, so this proves nothing." >&2; exit 1; fi
bare bash -c 'sw_vers -productVersion; xcodebuild -version; jq --version'

echo "== The one command"
bare tar -xzf "$given"
folder=$(basename "$(dirname ./*/record.sh)")
failed=
step=$(sed -n 's/^ *- run: //p' "$folder/node_modules/@qijenchen/app-design-system/cli/record-on-github.yml")
echo "$step"
bare env RECORD_DEVICE="${RECORD_DEVICE:-}" bash -c "$step" || failed=1
cp "$folder-from-mac.tgz" "$back"

if [ -n "$storybook" ]; then
  echo "== The app for the store has nothing of the recorder"
  cd "$folder"/apps/*
  project=$(echo *.xcodeproj)
  scheme=$(basename "$project" .xcodeproj)
  bare xcodebuild build -project "$project" -scheme "$scheme" -configuration Release -destination generic/platform=iOS \
    -derivedDataPath build/release CODE_SIGNING_ALLOWED=NO > build/release.log 2>&1 ||
    { grep -E "error:" build/release.log | sort -u; tail -20 build/release.log; exit 1; }
  traces='SPEC_RECORDER_|SpecStore|SpecNode|RecordingRemote'
  grep -rqE "$traces" "build/ios/Build/Products/Debug-iphonesimulator/$scheme.app" ||
    { echo "The debug build has no recorder either, so this check proves nothing." >&2; exit 1; }
  if grep -rlE "$traces" "build/release/Build/Products/Release-iphoneos/$scheme.app"; then
    echo "The release build has parts of the recorder." >&2
    exit 1
  fi
  cd "$work"

  echo "== The packed Storybook opens without Node"
  bare tar -xzf "$storybook"
  bare bash package/open.command > opened.txt 2>&1 &
  viewer=$!
  for _ in $(seq 100); do ! grep -q ^Closing opened.txt || break; sleep 0.2; done
  cat opened.txt
  # Every file comes as it is, and as what it is.
  address=http://localhost:6106/
  (cd package/site && find . -type f | sed 's|^\./||') > files.txt
  while IFS= read -r path; do printf 'url = "%s%s"\noutput = "got/%s"\n' $address "$path" "$path"; done < files.txt > get.txt
  curl -sS --fail --globoff --create-dirs -w '%{content_type}\n' -K get.txt | sort | uniq -c
  diff -r package/site got
  curl -sS "$address" | diff - package/site/index.html
  kill $viewer
  wait $viewer 2> /dev/null || true
  echo "$(wc -l < files.txt | tr -d ' ') files"
fi

network_back
echo "== GitHub was connected with:$addresses"
[ -z "$failed" ] || { echo "The one command failed." >&2; exit 1; }
