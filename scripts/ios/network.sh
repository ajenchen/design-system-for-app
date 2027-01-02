#!/bin/bash
# Lets a walk through Apple's apps cut the network, in CI only: the simulator has that of the Mac. The walk writes a word
# into build/network and goes on when build/network-is says the same: on, off (no server answers) or none (no connection).
#
#   scripts/ios/network.sh start | stop
set -euo pipefail
[ -n "${CI:-}" ] || { echo "Only in CI: it changes the network of the whole Mac." >&2; exit 1; }
cd "$(dirname "$0")/../.."

proxy() {
  networksetup -listallnetworkservices | tail -n +2 | grep -v '^\*' | while IFS= read -r service; do
    if [ "$1" = on ]; then
      sudo networksetup -setwebproxy "$service" 127.0.0.1 8899
      sudo networksetup -setsecurewebproxy "$service" 127.0.0.1 8899
      sudo networksetup -setproxybypassdomains "$service" localhost 127.0.0.1 "*.local"
    fi
    sudo networksetup -setwebproxystate "$service" "$1"
    sudo networksetup -setsecurewebproxystate "$service" "$1"
  done
}

isOnline() { curl --silent --head --noproxy '*' --max-time 3 https://github.com > /dev/null; }

# Without a connection the Mac cannot reach GitHub either, which gives a job up after some minutes. So it is never gone
# for longer than four.
follow() {
  card=$(route -n get default | awk '/interface:/ { print $2 }')
  is=on
  while sleep 0.2; do
    word=$(cat build/network)
    if [ "$is" = none ] && ((SECONDS > end)); then word=on; fi
    [ "$word" != "$is" ] || continue
    if [ "$word" = none ]; then
      sudo ifconfig "$card" down
      end=$((SECONDS + 240))
    elif [ "$is" = none ]; then
      sudo ifconfig "$card" up
      until isOnline; do sleep 1; done
    fi
    is=$word
    date "+%T $is"
    printf %s "$is" > build/network
    printf %s "$is" > build/network-is
  done
}

case $1 in
  start)
    mkdir -p build
    printf on > build/network
    python3 scripts/ios/network.py > build/network-hosts.log 2>&1 < /dev/null &
    sleep 2
    proxy on
    scutil --proxy
    follow > build/network.log 2>&1 < /dev/null &
    printf on > build/network-is
    ;;
  stop)
    printf on > build/network
    for _ in $(seq 60); do [ "$(cat build/network-is)" = on ] && break; sleep 1; done
    proxy off
    rm -f build/network-is
    xcrun simctl listapps booted | grep -o 'CFBundleIdentifier = .*' | sort > build/apps.log || true
    ;;
esac
