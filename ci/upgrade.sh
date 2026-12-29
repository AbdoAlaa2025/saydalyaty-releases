#!/usr/bin/env bash
# اختبار الترقية جوه المحاكي: تثبيت القديم، بيانات حقيقية، بعدين الجديد فوقه، والتأكد إن البيانات زي ما هي.
#
# **اللي الفحص ده بيغطيه:**
# - التثبيت فوق النسخة القديمة بيعدّي (مش بيرفض الحزمة).
# - versionName/versionCode بيتغيّروا فعلًا.
# - **ملفات بيانات التطبيق** (localStorage بتاع الـWebView + files + shared_prefs) بتفضل
#   موجودة **بنفس البصمات** بعد الترقية، والمقارنة بتحصل **قبل أي تشغيل جديد** عشان
#   كتابة التطبيق وقت الفتح ما تتحسبش على الترقية.
# - لو مفيش ملفات بيانات أصلًا، الفحص بيفشل — مش بيعدّي وهو مش بيفحص حاجة.
#
# **اللي الفحص ده ما بيغطيهوش (حد معروف):**
# - البيانات اللي بيتأكد منها هي بيانات أول تشغيل بتاعة التطبيق (الملف الشخصي والإعدادات)،
#   مش صنف أدخله المستخدم بإيده. حقن صنف حقيقي محتاج تحكم في الواجهة بإحداثيات لمس
#   بتتغير مع كل تصميم، وده بيدّي إنذارات كاذبة — أسوأ من حد معروف ومكتوب.
# - سلوك التثبيت لما المفتاح يكون اتغيّر (ده مش ترقية، ده إعادة تثبيت كاملة).
set -euo pipefail
PKG=com.aladdinadv.pharmacy

echo "==== ١) تثبيت القديم: $OLD_TAG ===="
adb install -r "$OLD_APK"
OLD_VER="$(adb shell dumpsys package "$PKG" | grep -m1 'versionName=' | tr -d '\r' | sed 's/.*versionName=//')"
OLD_CODE="$(adb shell dumpsys package "$PKG" | grep -m1 'versionCode=' | tr -d '\r' | sed 's/.*versionCode=//')"
echo "بعد تثبيت القديم: versionName=$OLD_VER versionCode=$OLD_CODE"


echo "==== ٢) بيانات حقيقية قبل الترقية ===="
# التطبيق ده WebView: بياناته في localStorage جوه مجلد الحزمة، مش SQLite باسم ثابت.
# فبنكتشف المجلد من الجهاز نفسه بدل ما نفترض اسم، وبناخد بصمة كل ملف بيانات.
# من غير بيانات أصلًا الاختبار بيعدّي وهو مش بيفحص حاجة — فده فشل صريح.
adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS >/dev/null 2>&1 || true
adb shell am force-stop "$PKG" >/dev/null 2>&1 || true
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1 || true
sleep 12
adb root >/dev/null 2>&1 || true
sleep 3
DATA_DIR="$(adb shell "ls -d /data/data/$PKG 2>/dev/null" | tr -d '\r')"
if [ -z "$DATA_DIR" ]; then
  echo "::error::مفيش مجلد بيانات للحزمة على الجهاز — مش قادر أفحص حاجة، والاختبار مش هيعتبر ده نجاح"
  exit 1
fi
echo "مجلد البيانات: $DATA_DIR"
adb shell "ls $DATA_DIR" | tr -d '\r' | sed 's/^/  /' || true

# كل ملفات البيانات (localStorage بتاع الـWebView + shared_prefs + files)
snapshot() {
  adb shell "cd $DATA_DIR 2>/dev/null && find . -type f \( -path '*Local Storage*' -o -path './files/*' -o -path './shared_prefs/*' \) -exec sha256sum {} \; 2>/dev/null" \
    | tr -d '\r' | sort
}
SNAP_BEFORE="$(snapshot)"
COUNT_BEFORE="$(printf '%s\n' "$SNAP_BEFORE" | grep -c . || true)"
echo "ملفات بيانات قبل الترقية: $COUNT_BEFORE"
if [ "${COUNT_BEFORE:-0}" -lt 1 ]; then
  echo "::error::مفيش أي ملف بيانات اتكتب بعد أول تشغيل — الاختبار مش بيفحص بيانات أصلًا"
  exit 1
fi
printf '%s\n' "$SNAP_BEFORE" | sed 's/^/  /' | head -20

echo "==== ٣) تثبيت الجديد فوقه: $NEW_TAG ===="
adb install -r "$NEW_APK"
NEW_VER="$(adb shell dumpsys package "$PKG" | grep -m1 'versionName=' | tr -d '\r' | sed 's/.*versionName=//')"
NEW_CODE="$(adb shell dumpsys package "$PKG" | grep -m1 'versionCode=' | tr -d '\r' | sed 's/.*versionCode=//')"
echo "بعد تثبيت الجديد: versionName=$NEW_VER versionCode=$NEW_CODE"

echo "==== ٣) بيانات الحزمة على الجهاز ===="
adb shell dumpsys package "$PKG" | grep -E "versionName|versionCode|firstInstallTime|lastUpdateTime" | head -6


echo "==== ٤) البيانات بعد الترقية (قبل أي تشغيل جديد) ===="
SNAP_AFTER="$(snapshot)"
COUNT_AFTER="$(printf '%s\n' "$SNAP_AFTER" | grep -c . || true)"
echo "ملفات بيانات بعد الترقية: $COUNT_AFTER"
if [ "${COUNT_AFTER:-0}" -lt 1 ]; then
  echo "::error::البيانات اختفت بعد الترقية — دول $COUNT_BEFORE ملف قبلها وصفر بعدها"
  exit 1
fi
if [ "$SNAP_BEFORE" != "$SNAP_AFTER" ]; then
  echo "::error::الترقية غيّرت ملفات بيانات التطبيق:"
  diff <(printf '%s\n' "$SNAP_BEFORE") <(printf '%s\n' "$SNAP_AFTER") | head -20 || true
  exit 1
fi
echo "البيانات سليمة: نفس $COUNT_AFTER ملف بنفس البصمات قبل وبعد الترقية"

echo "==== ٥) لقطة من شاشة البداية الفعلية ===="
OUT="${GITHUB_WORKSPACE:-$(pwd)}"
# نمنع ديالوج إذن الإشعارات إنه يغطي الشاشة (API 33+)
adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS >/dev/null 2>&1 || true
adb shell am force-stop "$PKG" >/dev/null 2>&1 || true
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1 || true
# سلسلة لقطات كل ١.٥ ثانية: شاشة البداية بتظهر في لحظة مش ثابتة على المحاكي
for i in $(seq 1 16); do
  sleep 0.5
  adb exec-out screencap -p > "$OUT/frame-$i.png" 2>/dev/null || true
done
ls -l "$OUT"/screen-*.png 2>/dev/null || true

echo "==== ٦) التطبيق بيفتح؟ ===="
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
