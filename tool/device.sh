#!/usr/bin/env bash
set -euo pipefail
mkdir -p screenshots reports
trap 'adb logcat -d -b crash >reports/crash.log || true; adb logcat -d -t 1500 >reports/logcat.txt || true; adb exec-out screencap -p >screenshots/final.png || true' EXIT
adb shell wm size "$1"
adb shell wm density "$2"
adb logcat -c
timeout 15m flutter drive --driver=test_driver/integration_test.dart --target=integration_test/browser_test.dart -d "$(adb devices | awk '/^emulator-.*device$/ {print $1; exit}')" 2>&1 |
  tee reports/integration.txt |
  while IFS= read -r line; do
    printf '%s\n' "$line"
    if [[ $line =~ CAPTURE_SCREEN=([0-9]+-[a-z]+) ]]; then
      adb exec-out screencap -p </dev/null >"screenshots/${BASH_REMATCH[1]}.png"
    fi
  done
for screen in 01-home 02-settings 03-amoled 04-student 05-tabs 06-privacy 07-reader; do
  test -s "screenshots/$screen.png"
done
