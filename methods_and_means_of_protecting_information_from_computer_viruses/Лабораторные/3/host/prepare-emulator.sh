#!/usr/bin/env bash
# Подготавливает тестовые данные в запущенном эмуляторе Android (adb).
# Использование: host/prepare-emulator.sh
set -euo pipefail

cd "$(dirname "$0")/.."

adb wait-for-device
adb shell settings put secure location_mode 3
adb emu geo fix 39.7188 47.2225
adb emu sms send +79990001122 "Тестовое SMS для лабораторной работы 3"

adb shell "content insert --uri content://com.android.contacts/raw_contacts --bind account_type:s:LOCAL --bind account_name:s:LOCAL --bind display_name:s:'Иванов Иван'"
adb shell "content insert --uri content://com.android.contacts/data --bind raw_contact_id:i:1 --bind mimetype:s:vnd.android.cursor.item/name --bind data1:s:'Иванов Иван' --bind data2:s:'Иван' --bind data3:s:'Иванов'"
adb shell "content insert --uri content://com.android.contacts/data --bind raw_contact_id:i:1 --bind mimetype:s:vnd.android.cursor.item/phone_v2 --bind data1:s:+79990000001 --bind data2:i:2"

# Meterpreter android_geolocate читает last known location NETWORK_PROVIDER.
# В эмуляторе сетевой провайдер пуст, поэтому задаём тестовые координаты
# через mock-location (вспомогательное приложение NetLoc, только для стенда).
adb install -g host/netloc/netloc.apk
adb shell appops set com.example.netloc android:mock_location allow
adb shell am start -n com.example.netloc/.MainActivity

echo "Эмулятор подготовлен: контакт, SMS, GPS и network-координаты заданы."
