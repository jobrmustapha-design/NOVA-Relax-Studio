#!/usr/bin/env bash
# Emulator smoke test: install the release APK, launch it, verify the
# process stays alive and no fatal exception hits logcat.
# Runs inside reactivecircus/android-emulator-runner (adb available).
set -ux
trap 'adb logcat -d > logcat.txt 2>/dev/null || echo "no logcat" > logcat.txt' EXIT
PKG=com.elaprint.novarelax
echo "Artifact tree:"; find builds -type f | head -20
APK=$(find builds -name 'app-release.apk' | head -1)
if [ -z "$APK" ]; then echo "APK not found in artifact"; exit 1; fi
echo "Installing $APK"
adb install -r "$APK" || exit 1
adb logcat -c || true
adb shell am start -n $PKG/.MainActivity
sleep 25
adb shell dumpsys activity activities | grep -A2 -i "$PKG" | head -20 || true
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
# Regression guard for the exact 4.0.0/4.0.1 Redmi crash.
if grep -qE "WorkDatabase|InitializationProvider|WorkManagerInitializer" logcat.txt && grep -q "FATAL EXCEPTION" logcat.txt; then
  echo "WorkManager/Room startup crash signature in logcat"
  grep -E "FATAL EXCEPTION|WorkDatabase|InitializationProvider" logcat.txt | head -20
  exit 1
fi
echo "Smoke OK: app alive after 25s, no fatal exception"
