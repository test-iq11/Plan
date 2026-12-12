#!/usr/bin/env bash
set -euo pipefail
apk="${1:?Provide the signed release APK}"
package="${2:-iq.school.khattati.plan}"
activity="$package/iq.school.khattati.plan.MainActivity"
app_dir="$(cd "$(dirname "$0")/.." && pwd)"
evidence="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/khattati-smoke"
mkdir -p "$evidence"

diagnostics() {
  adb exec-out screencap -p > "$evidence/failure.png" || true
  adb shell dumpsys window windows > "$evidence/windows.txt" || true
  adb logcat -d -s AndroidRuntime flutter ActivityTaskManager > "$evidence/logcat.txt" || true
  tail -n 35 "$evidence/logcat.txt" || true
}
trap 'if [[ $? != 0 ]]; then diagnostics; fi' EXIT

adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb shell svc wifi disable
adb shell svc data disable
adb install --no-incremental -r "$apk"
adb logcat -c
adb shell am start -W -S -n "$activity" | tee "$evidence/start.txt"
grep -F 'Status: ok' "$evidence/start.txt"
pid="$(adb shell pidof "$package" | tr -d '\r')"
test -n "$pid"

same_process() {
  [[ "$(adb shell pidof "$package" | tr -d '\r')" == "$pid" ]]
}

# Check a single fresh snapshot instead of running two adb-to-grep pipelines.
# Flutter exposes Semantics.identifier as resource-id on Android.
xml="$evidence/ui.xml"
for attempt in {1..6}; do
  same_process
  remote="/sdcard/khattati-$attempt.xml"
  if timeout 12 adb shell uiautomator dump "$remote" &&
     adb exec-out cat "$remote" > "$xml" &&
     grep -Fq "package=\"$package\"" "$xml" &&
     grep -Eq 'plan_daily|الخطة اليومية' "$xml" &&
     grep -Eq 'plan_annual|الخطة السنوية' "$xml"; then
    same_process
    echo "Both planning destinations are present in the offline app."
    exit 0
  fi
  sleep 2
done

# Some Android images expose only FlutterView. In that case require an actual
# round trip in the signed APK. A splash screen or a live PID cannot pass.
echo 'Checking the rendered tab bar by switching daily -> annual -> daily.'
cd "$app_dir"
dart compile exe tool/tab_probe.dart -o "$evidence/tab-probe"
check_tab() {
  local tab="$1" snapshot="$evidence/$2.png" point
  for attempt in {1..5}; do
    same_process || return 1
    if adb exec-out screencap -p > "$snapshot" &&
       point="$("$evidence/tab-probe" "$snapshot" "$tab")"; then
      if [[ "$2" != returned ]]; then
        read -r x y <<< "$point"
        adb shell input tap "$x" "$y"
        sleep 1
      fi
      return 0
    fi
    sleep 2
  done
  echo "Could not confirm the $tab tab in $snapshot" >&2
  return 1
}
check_tab daily initial
check_tab annual annual
check_tab daily returned
same_process
echo 'Offline daily and annual tabs responded in the same app process.'
