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

flutter build apk --debug --target-platform "${PLATFORM:-android-arm64}" \
  --target integration_test/device_test.dart --dart-define=PAISAPILOT_DEVICE_TEST=true

built=$("$aapt" dump badging "$apk" | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
if [ "$built" != "$app" ]; then
  echo "Refusing to install: the APK is $built, not $app." >&2
  exit 1
fi

manifest=$("$aapt" dump xmltree "$apk" AndroidManifest.xml)
case "$manifest" in
  *AlertListener*|*NotificationListenerService*|*BIND_NOTIFICATION_LISTENER*|*SMS*|*RECEIVE_MMS*|*WAP_PUSH*|*POST_NOTIFICATIONS*|*RECORD_AUDIO*|*android.intent.action.SEND*)
    echo "Unsafe QA manifest. Refusing installation." >&2
    exit 1 ;;
  *android.intent.action.MAIN*) ;;
  *) echo "Cannot verify the QA manifest." >&2; exit 1 ;;
esac

# Never replace an existing installation or remove its data.
installed=$(adb shell pm list packages -u "$app")
if [ -n "$installed" ]; then
  echo "An existing QA package was found. Use a clean emulator." >&2
  exit 1
fi
adb install "$apk"
trap 'adb uninstall "$app" >/dev/null 2>&1 || true' EXIT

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
    if [ "$tries" -ge 90 ]; then break; fi
    sleep 1
  done
  echo "== $run run"
  checked=$(echo "$log" | grep -c "CHECKED $run:" || true)
  case $checked$log in
    2*'All tests passed!'*) ;;
    *) echo "$log" | tail -80; echo "The $run run didn't pass. Is the phone unlocked?" >&2; exit 1 ;;
  esac
done

echo "Passed both runs in the isolated QA package."
