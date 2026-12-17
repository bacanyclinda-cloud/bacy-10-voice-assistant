#!/usr/bin/env bash
set -euo pipefail
# Only run in the fresh, disposable CI emulator.
[[ "$GITHUB_ACTIONS" == true && "$(adb get-serialno)" == emulator-* ]]
pkg=za.co.bacy10.gesturetest
ns=com.livekit.example.VoiceAssistantFlutter
adb install --no-streaming "$(find fixture/build/outputs/apk/debug/ -name '*.apk' | head -1)"
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb shell settings put secure enabled_accessibility_services "$pkg/$ns.BacyAccessibilityService"
adb shell settings put secure accessibility_enabled 1
sleep 2
adb shell am start -W -n "$pkg/$ns.GestureCheck"
for attempt in {1..50}; do
    sleep 1
    adb logcat -d -s GestureQA AndroidRuntime > /tmp/result
    if grep -qE 'COMPLETE|FAIL|FATAL EXCEPTION' /tmp/result; then break; fi
done
cat /tmp/result
grep -q 'COMPLETE 16' /tmp/result
