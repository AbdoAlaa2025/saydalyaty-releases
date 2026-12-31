#!/usr/bin/env bash
# لقطة من شاشة البداية جوه النسخة المتثبتة.
# مهم: android-emulator-runner بيشغّل كل سطر في شِل لوحده، فكل المنطق لازم يكون في ملف واحد.
set -euo pipefail
PKG=com.aladdinadv.pharmacy
ACT="$PKG/.MainActivity"

echo "==== ١) تثبيت الـAPK المنشور ===="
ls -l "$APK"
adb install -r "$APK"

echo "==== ٢) الحزمة متثبتة؟ ===="
adb shell pm list packages | grep -F "$PKG" || { echo "FAIL: الحزمة مش متثبتة"; exit 1; }
adb shell dumpsys package "$PKG" | grep -E 'versionName|versionCode' | head -2

echo "==== ٣) فتح التطبيق ===="
adb shell am force-stop "$PKG" || true
adb shell am start -W -n "$ACT"
adb shell dumpsys activity activities | grep -m1 'mResumedActivity' || true

echo "==== ٤) تصوير ===="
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
