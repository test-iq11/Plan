#!/usr/bin/env bash
set -euo pipefail
apk="${1:?Provide the signed release APK}"
package="${2:-iq.school.khattati.plan}"
activity="$package/iq.school.khattati.plan.MainActivity"
adb shell svc wifi disable
adb shell svc data disable
adb install -r "$apk"
adb logcat -c
adb shell am start -W -n "$activity"

for attempt in {1..12}; do
  if adb shell uiautomator dump /sdcard/khattati-ui.xml >/dev/null &&
     adb shell cat /sdcard/khattati-ui.xml | grep -F 'الخطة اليومية' >/dev/null &&
     adb shell cat /sdcard/khattati-ui.xml | grep -F 'الخطة السنوية' >/dev/null; then
    adb shell pidof "$package"
    printf '%s\n' 'Flutter started offline and exposed both planning destinations.'
    exit 0
  fi
  sleep 2
done
adb logcat -d -s AndroidRuntime flutter
exit 1
