#!/usr/bin/env bash
set -euo pipefail
apk="${1:?Provide the signed release APK}"
package=iq.school.khattati.plan
activity="$package/.MainActivity"
adb shell svc wifi disable
adb shell svc data disable
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb install --no-incremental -r "$apk"
adb shell wm dismiss-keyguard
adb logcat -c
adb shell am start -W -n "$activity"

for attempt in {1..18}; do
  if adb shell uiautomator dump /sdcard/khattati-ui.xml >/dev/null &&
     adb shell cat /sdcard/khattati-ui.xml | grep -F 'الخطة اليومية' >/dev/null &&
     adb shell cat /sdcard/khattati-ui.xml | grep -F 'الخطة السنوية' >/dev/null; then
    adb shell pidof "$package"
    printf '%s\n' 'Flutter started offline and exposed both planning destinations.'
    exit 0
  fi
  sleep 2
done
adb shell dumpsys activity activities | grep -E 'mResumedActivity|topResumedActivity' || true
adb shell cat /sdcard/khattati-ui.xml | head -c 14000 || true
adb logcat -d -s AndroidRuntime flutter
exit 1
