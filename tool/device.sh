#!/usr/bin/env bash
set -euo pipefail
mkdir -p screenshots reports
trap 'adb logcat -d -b crash >reports/crash.log || true; adb logcat -d -t 1500 >reports/logcat.txt || true; adb exec-out screencap -p >screenshots/final.png || true' EXIT
adb shell wm size "$1"
adb shell wm density "$2"
adb logcat -c
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/browser_test.dart -d "$(adb devices | awk '/^emulator-.*device$/ {print $1; exit}')" 2>&1 | tee reports/integration.txt
