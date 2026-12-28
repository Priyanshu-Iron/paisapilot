#!/bin/sh
# Tests the encrypted ledger on a connected Android phone, in a separate app with its own storage.
# It never installs, stops or removes the real PaisaPilot. Uses made-up payments only.
#
# Needs ANDROID_HOME and JAVA_HOME, flutter on PATH, and one unlocked phone with USB debugging.
# For an emulator on an Intel machine, set PLATFORM=android-x64.
set -eu
cd "$(dirname "$0")/../app"

real=io.github.priyanshuiron.paisapilot
app=$real.devicetest
apk=build/app/outputs/flutter-apk/app-debug.apk
aapt=$(ls "$ANDROID_HOME"/build-tools/*/aapt | tail -1)

real_app() { adb shell dumpsys package "$real" | grep -E 'versionCode|firstInstallTime|lastUpdateTime' || true; }

flutter build apk --debug --target-platform "${PLATFORM:-android-arm64}" \
  --target integration_test/device_test.dart --dart-define=PAISAPILOT_DEVICE_TEST=true

built=$("$aapt" dump badging "$apk" | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
if [ "$built" != "$app" ]; then
  echo "Refusing to install: the APK is $built, not $app." >&2
  exit 1
fi

before=$(real_app)
trap 'adb uninstall "$app" >/dev/null 2>&1 || true' EXIT
adb uninstall "$app" >/dev/null 2>&1 || true
adb install "$apk"

for run in first second; do
  adb shell am force-stop "$app"
  start=$(adb shell date +%s | tr -d '\r')
  adb shell am start -W -n "$app/$real.MainActivity" >/dev/null
  tries=0
  while :; do
    pid=$(adb shell pidof "$app" | tr -d '\r' || true)
    log=$([ -z "$pid" ] || adb logcat -d -T "$start.000" --pid="$pid" -s flutter:V)
    case $log in *'All tests passed!'* | *'Some tests failed'*) break ;; esac
    tries=$((tries + 1))
    if [ "$tries" -ge 45 ]; then break; fi
    sleep 1
  done
  echo "== $run run"
  echo "$log" | sed 's/.*flutter *: //'
  checked=$(echo "$log" | grep -c "CHECKED $run:" || true)
  case $checked$log in
    2*'All tests passed!'*) ;;
    *) echo "The $run run didn't pass. Is the phone unlocked?" >&2; exit 1 ;;
  esac
done

if [ "$(real_app)" != "$before" ]; then
  echo "The real PaisaPilot changed during the test." >&2
  exit 1
fi
echo "Passed. The real PaisaPilot wasn't touched."
