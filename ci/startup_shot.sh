#!/usr/bin/env bash
# لقطة من شاشة البداية جوه النسخة المتثبتة.
# مهم: android-emulator-runner بيشغّل كل سطر في شِل لوحده، فكل المنطق لازم يكون في ملف واحد.
set -euo pipefail
PKG=com.aladdinadv.pharmacy
ACT="$PKG/.MainActivity"

echo "==== ١) تثبيت الـAPK المنشور ===="
ls -l "$APK"
# -g: منح الصلاحيات وقت التثبيت عشان نافذة الصلاحيات ما تغطّيش شاشة البداية
adb install -g -r "$APK"

echo "==== ٢) الحزمة متثبتة؟ ===="
adb shell pm list packages | grep -F "$PKG" || { echo "FAIL: الحزمة مش متثبتة"; exit 1; }
adb shell dumpsys package "$PKG" | grep -E 'versionName|versionCode' | head -2

echo "==== ٣) فتح التطبيق ===="
adb shell pm grant "$PKG" android.permission.CAMERA 2>/dev/null || true
adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS 2>/dev/null || true
adb shell am force-stop "$PKG" || true
adb shell am start -W -n "$ACT"
# نافذة صلاحيات أو إعلان نظام ممكن يغطّي الشاشة — بنقفلها بس لو هي اللي في المقدمة،
# وممنوع نضغط BACK والتطبيق نفسه في المقدمة (الضغطة بتقفله وترجع للهوم).
for i in 1 2 3 4; do
  sleep 2
  FRONT="$(adb shell dumpsys activity activities | grep -m1 'mResumedActivity' || true)"
  echo "  المقدمة: $FRONT"
  case "$FRONT" in
    *com.aladdinadv.pharmacy*) break ;;
    *permissioncontroller*|*packageinstaller*|*Settings*) adb shell input keyevent KEYCODE_BACK || true ;;
    *) adb shell am start -W -n "$ACT" >/dev/null || true ;;
  esac
done
FRONT="$(adb shell dumpsys activity activities | grep -m1 'mResumedActivity' || true)"
case "$FRONT" in
  *com.aladdinadv.pharmacy*) echo "  التطبيق في المقدمة — تمام" ;;
  *) echo "FAIL: التطبيق مش في المقدمة، اللي ظاهر: $FRONT"; exit 1 ;;
esac
adb shell dumpsys activity activities | grep -m1 'mResumedActivity' || true

echo "==== ٤) إيه اللي في المقدمة قبل التصوير ===="
adb shell dumpsys activity activities | grep -m1 'mResumedActivity' || true

echo "==== ٥) تصوير ===="
mkdir -p shots
sleep 3;  adb exec-out screencap -p > shots/startup-03s.png
sleep 5;  adb exec-out screencap -p > shots/startup-08s.png
sleep 7;  adb exec-out screencap -p > shots/startup-15s.png
for f in shots/*.png; do echo "$f: $(stat -c%s "$f") bytes"; done
# لقطة صغيرة الحجم = شاشة سودة أو فاضية، فبنفشل بدل ما نبعت صورة مش مفيدة
for f in shots/*.png; do s=$(stat -c%s "$f"); [ "$s" -gt 20000 ] || { echo "FAIL: $f صغيرة ($s بايت) — الشاشة مش مرسومة"; exit 1; }; done
echo "==== ٥) إيه اللي على الشاشة فعلًا (نص) ===="
adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true
adb shell cat /sdcard/ui.xml 2>/dev/null | head -c 1500 || true
echo
adb shell wm size; adb shell wm density
echo "OK: اللقطات اتاخدت"
