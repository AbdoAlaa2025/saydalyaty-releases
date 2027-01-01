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
# نوافذ النظام (ANR بتاع اللانشر، تقارير كراش) بتظهر فوق التطبيق في المحاكي وتفسد اللقطة
# مش بنخفي عطل التطبيق: بنخفي نوافذ النظام (ANR اللانشر) وبنسجّلها في اللوج
adb shell settings put global hide_error_dialogs 1 2>/dev/null || true
echo "  hide_error_dialogs=1 (نوافذ ANR بتاعة النظام متخفية — التطبيق نفسه لو وقع بيتسجل في logcat)"
adb shell dumpsys window 2>/dev/null | grep -m1 'mCurrentFocus' || true

adb shell am start -W -n "$ACT"
# نافذة صلاحيات أو إعلان نظام ممكن يغطّي الشاشة — بنقفلها بس لو هي اللي في المقدمة،
# وممنوع نضغط BACK والتطبيق نفسه في المقدمة (الضغط بيقفله ويرجع للهوم).
front(){ adb shell dumpsys window 2>/dev/null | grep -m1 'mCurrentFocus' || true; }
for i in 1 2 3 4; do
  sleep 2
  F="$(front)"; echo "  المقدمة: $F"
  case "$F" in
    *com.aladdinadv.pharmacy*) break ;;
    *permissioncontroller*|*packageinstaller*|*Settings*) adb shell input keyevent KEYCODE_BACK || true ;;
    *) adb shell am start -W -n "$ACT" >/dev/null 2>&1 || true ;;
  esac
done
F="$(front)"; echo "  المقدمة النهائية: $F"
case "$F" in
  *com.aladdinadv.pharmacy*) echo "  التطبيق في المقدمة — تمام" ;;
  *) echo "WARN: مش متأكد إن التطبيق في المقدمة (dumpsys مرجّعش اسمه) — هنصوّر ونشوف" ;;
esac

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
