#!/bin/sh
# Checks an update on an emulator, in the separate test app: an earlier version's test saves its
# made-up ledger, this version is installed over it, and this version's test reads that ledger.
#
#   sh tool/update_test.sh OLD.apk NEW.apk
#
# Both are builds of integration_test/device_test.dart with PAISAPILOT_DEVICE_TEST=true, signed
# with the same key, or Android refuses the second. An earlier version's test app still has the
# alert listener, so this runs only on an emulator, never on a phone. Needs ANDROID_HOME and adb
# on PATH.
set -eu

old=$1
new=$2
real=io.github.priyanshuiron.paisapilot
app=$real.devicetest
aapt=$(ls "$ANDROID_HOME"/build-tools/*/aapt | tail -1)

device=${ANDROID_SERIAL:-$(adb devices | sed -n 's/^\(emulator-[0-9]*\)[[:space:]]*device$/\1/p' | head -1)}
case $device in
  emulator-*) ;;
  *) echo "No emulator. This never runs on a phone." >&2; exit 1 ;;
esac
on() { adb -s "$device" "$@"; }

for apk in "$old" "$new"; do
  built=$("$aapt" dump badging "$apk" | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
  if [ "$built" != "$app" ]; then
    echo "Refusing to install: $apk is $built, not $app." >&2
    exit 1
  fi
done
code() { "$aapt" dump badging "$1" | sed -n "s/^package: .*versionCode='\([0-9]*\)'.*/\1/p"; }
if [ "$(code "$new")" -le "$(code "$old")" ]; then
  echo "$new is not a later version than $old." >&2
  exit 1
fi

if [ -n "$(on shell pm list packages -u "$app")" ]; then
  echo "An existing QA package was found. Use a clean emulator." >&2
  exit 1
fi
trap 'on uninstall "$app" >/dev/null 2>&1 || true' EXIT

# Starts the test app and waits for its verdict. $1 names the run, $2 is how many checks it has.
run() {
  on shell am force-stop "$app"
  start=$(on shell date +%s | tr -d '\r')
  on shell am start -W -n "$app/$real.MainActivity" >/dev/null
  tries=0
  while :; do
    pid=$(on shell pidof "$app" | tr -d '\r' || true)
    log=$([ -z "$pid" ] || on logcat -d -T "$start.000" --pid="$pid" -s flutter:V)
    case $log in *'All tests passed!'* | *'Some tests failed'*) break ;; esac
    tries=$((tries + 1))
    if [ "$tries" -ge 90 ]; then break; fi
    sleep 1
  done
  echo "== $1"
  echo "$log" | grep -E 'CHECKED|tests passed|tests failed' || true
  checked=$(echo "$log" | grep -c "CHECKED $1:" || true)
  case $checked$log in
    "$2"*'All tests passed!'*) ;;
    *) echo "$log" | tail -60; echo "The $1 run didn't pass." >&2; exit 1 ;;
  esac
}

on install "$old"
run first 2
before=$(on shell dumpsys package "$app" | sed -n 's/^ *firstInstallTime=//p' | head -1)

on shell am force-stop "$app"
on install -r "$new"
after=$(on shell dumpsys package "$app" | sed -n 's/^ *firstInstallTime=//p' | head -1)
installed=$(on shell dumpsys package "$app" | sed -n 's/^ *versionCode=\([0-9]*\).*/\1/p' | head -1)
if [ "$before" != "$after" ] || [ "$installed" != "$(code "$new")" ]; then
  echo "Not an update in place: installed $before, then $after, version code $installed." >&2
  exit 1
fi
run update 2

echo "Updated from version code $(code "$old") to $installed. The earlier ledger was kept."
