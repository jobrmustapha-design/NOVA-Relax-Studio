#!/usr/bin/env bash
# Emulator smoke test: install the release APK, launch it, verify the
# process stays alive and no fatal exception hits logcat.
# Runs inside reactivecircus/android-emulator-runner (adb available).
set -u
PKG=com.elaprint.novarelax
echo "Artifact tree:"; find builds -type f | head -20
APK=$(find builds -name 'app-release.apk' | head -1)
if [ -z "$APK" ]; then echo "APK not found in artifact"; exit 1; fi
echo "Installing $APK"
adb install -r "$APK" || exit 1
adb shell am start -n $PKG/.MainActivity
sleep 25
adb shell screencap -p /sdcard/smoke.png
adb pull /sdcard/smoke.png smoke.png || true
adb logcat -d > logcat.txt || true
PID=$(adb shell pidof $PKG | tr -d '\r')
if [ -z "$PID" ]; then
  echo "APP NOT RUNNING - launch crash"
  tail -n 300 logcat.txt
  exit 1
fi
echo "App alive, pid $PID"
if grep -E "FATAL EXCEPTION" -A 5 logcat.txt | grep -q "$PKG"; then
  echo "FATAL EXCEPTION for $PKG in logcat"
  exit 1
fi
echo "Smoke OK: app alive after 25s, no fatal exception"
