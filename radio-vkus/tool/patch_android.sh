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

echo "AndroidManifest.xml готов:"
cat "$M"
