#!/usr/bin/env bash
# اختبار الترقية جوه المحاكي: تثبيت القديم، بعدين الجديد فوقه، وقراءة النسخة قبل وبعد.
# الملف بيتشغّل كسكربت واحد لأن أكشن المحاكي بينفّذ كل سطر في shell لوحده،
# فالمتغيرات ما تفضلش من سطر لسطر (وده اللي خلّى القياس يطلع فاضي في أول محاولة ناجحة).
set -euo pipefail
PKG=com.aladdinadv.pharmacy

echo "==== ١) تثبيت القديم: $OLD_TAG ===="
adb install -r "$OLD_APK"
OLD_VER="$(adb shell dumpsys package "$PKG" | grep -m1 'versionName=' | tr -d '\r' | sed 's/.*versionName=//')"
OLD_CODE="$(adb shell dumpsys package "$PKG" | grep -m1 'versionCode=' | tr -d '\r' | sed 's/.*versionCode=//')"
echo "بعد تثبيت القديم: versionName=$OLD_VER versionCode=$OLD_CODE"

echo "==== ٢) تثبيت الجديد فوقه: $NEW_TAG ===="
adb install -r "$NEW_APK"
NEW_VER="$(adb shell dumpsys package "$PKG" | grep -m1 'versionName=' | tr -d '\r' | sed 's/.*versionName=//')"
NEW_CODE="$(adb shell dumpsys package "$PKG" | grep -m1 'versionCode=' | tr -d '\r' | sed 's/.*versionCode=//')"
echo "بعد تثبيت الجديد: versionName=$NEW_VER versionCode=$NEW_CODE"

echo "==== ٣) بيانات الحزمة على الجهاز ===="
adb shell dumpsys package "$PKG" | grep -E "versionName|versionCode|firstInstallTime|lastUpdateTime" | head -6

echo "==== ٤) لقطة من شاشة البداية الفعلية ===="
OUT="${GITHUB_WORKSPACE:-$(pwd)}"
# نمنع ديالوج إذن الإشعارات إنه يغطي الشاشة (API 33+)
adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS >/dev/null 2>&1 || true
adb shell am force-stop "$PKG" >/dev/null 2>&1 || true
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1 || true
sleep 2
adb exec-out screencap -p > "$OUT/screen-1-system.png" 2>/dev/null || true
sleep 2
adb exec-out screencap -p > "$OUT/screen-2-splash.png" 2>/dev/null || true
sleep 7
adb exec-out screencap -p > "$OUT/screen-3-app.png" 2>/dev/null || true
ls -l "$OUT"/screen-*.png 2>/dev/null || true

echo "==== ٥) التطبيق بيفتح؟ ===="
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1 || true
sleep 6
if adb shell pidof "$PKG" >/dev/null 2>&1; then echo "التطبيق شغّال"; else echo "التطبيق مش شغّال (مش شرط فشل)"; fi

echo "==== النتيجة ===="
echo "old=$OLD_VER ($OLD_CODE)"
echo "new=$NEW_VER ($NEW_CODE)"
if [ -z "$OLD_VER" ] || [ -z "$NEW_VER" ]; then
  echo "::error::مقدرتش أقرا النسخة من الجهاز — القياس نفسه بايظ مش الترقية"; exit 1
fi
if [ "$OLD_VER" = "$NEW_VER" ]; then
  echo "::error::النسخة ما اتغيرتش بعد التثبيت ($OLD_VER) — الترقية فشلت"; exit 1
fi
echo "الترقية نجحت: من $OLD_VER لـ$NEW_VER"
