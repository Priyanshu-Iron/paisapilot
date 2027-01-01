#!/bin/sh
# Starts a fresh Android emulator on a GitHub runner, offline and without animations, and waits
# until it is ready. Nothing on it is kept. Needs ANDROID_HOME and RUNNER_TEMP.
set -eu

image=${IMAGE:-system-images;android-35;default;x86_64}
# The two tools below look in different places unless they are told.
export ANDROID_AVD_HOME="$RUNNER_TEMP/avd"
mkdir -p "$ANDROID_AVD_HOME"
sudo chmod 666 /dev/kvm
tools="$ANDROID_HOME/cmdline-tools/latest/bin"
(yes || true) | "$tools/sdkmanager" --install emulator platform-tools "$image" > /dev/null
echo no | "$tools/avdmanager" create avd --name test --package "$image" --device pixel_6
nohup "$ANDROID_HOME/emulator/emulator" -avd test -no-window -no-audio -no-boot-anim \
  -no-snapshot -gpu swiftshader_indirect -memory 3072 > "$RUNNER_TEMP/emulator.log" 2>&1 &
adb=$ANDROID_HOME/platform-tools/adb
timeout 120 "$adb" wait-for-device
timeout 300 sh -c "until [ \"\$($adb shell getprop sys.boot_completed | tr -d '\r')\" = 1 ]; do sleep 2; done"
for scale in window_animation_scale transition_animation_scale animator_duration_scale; do
  "$adb" shell settings put global "$scale" 0
done
# Nothing that is tried here may reach a real service.
"$adb" shell cmd connectivity airplane-mode enable
"$adb" shell cmd connectivity airplane-mode
