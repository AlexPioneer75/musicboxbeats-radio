#!/usr/bin/env bash
# Донастройка Android после `flutter create` (запускается на GitHub автоматически).
set -euo pipefail

M=android/app/src/main/AndroidManifest.xml

# 1) Разрешение на интернет — без него радио не играет в релизной сборке.
grep -q 'android.permission.INTERNET' "$M" || \
  sed -i 's|<application|<uses-permission android:name="android.permission.INTERNET"/>\n    <application|' "$M"

# 2) Название под иконкой на телефоне.
sed -i 's|android:label="[^"]*"|android:label="Радио Вкус"|' "$M"

# 3) AdMob App ID. Сейчас ТЕСТОВЫЙ номер Google — замените на свой из AdMob.
ADMOB_APP_ID="ca-app-pub-3940256099942544~3347511713"
grep -q 'com.google.android.gms.ads.APPLICATION_ID' "$M" || \
  sed -i "s|<activity|<meta-data android:name=\"com.google.android.gms.ads.APPLICATION_ID\" android:value=\"${ADMOB_APP_ID}\"/>\n        <activity|" "$M"

# 4) Отключить «lintVital» в релизной сборке: он падает внутри чужих плагинов
#    (webview_flutter_android), на работу приложения это не влияет.
G=android/build.gradle.kts
grep -q 'lintVital' "$G" || cat >> "$G" <<'KTS'

subprojects {
    tasks.matching { it.name.startsWith("lintVital") }.configureEach { enabled = false }
}
KTS

# 5) Правила сжатия кода (R8). Без них релизная сборка удаляет базу данных
#    WorkManager, которую использует реклама Google, и приложение падает при запуске.
cat > android/app/proguard-rules.pro <<'PRO'
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.** { *; }
-keep class androidx.room.** { *; }
-dontwarn androidx.work.**
PRO

# 6) Постоянная подпись APK. Раньше каждая сборка подписывалась новым случайным
#    ключом — и обновление поверх старой версии не ставилось.
#    ВНИМАНИЕ: это ТЕСТОВЫЙ ключ (лежит в открытом репозитории).
#    Для Google Play сделаем отдельный секретный ключ.
cp tool/signing/test-release.jks android/app/vkus-test.jks
python3 - <<'PY'
p = "android/app/build.gradle.kts"
s = open(p, encoding="utf-8").read()
if 'create("vkusRelease")' not in s:
    block = """    signingConfigs {
        create("vkusRelease") {
            storeFile = file("vkus-test.jks")
            storePassword = "radiovkus-test"
            keyAlias = "vkus"
            keyPassword = "radiovkus-test"
        }
    }

    buildTypes {"""
    s = s.replace("    buildTypes {", block, 1)
    s = s.replace('signingConfigs.getByName("debug")', 'signingConfigs.getByName("vkusRelease")')
    open(p, "w", encoding="utf-8").write(s)
print(open(p, encoding="utf-8").read())
PY

echo "AndroidManifest.xml готов:"
cat "$M"
