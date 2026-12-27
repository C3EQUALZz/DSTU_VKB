#!/usr/bin/env bash
# Проверяет структуру, манифест, разрешения и подпись сгенерированного APK.
# Использование: inspect-apk.sh [путь_к_apk]
set -euo pipefail

APK="${1:-/lab/out/andro.apk}"

if [[ ! -f "$APK" ]]; then
    echo "APK не найден: $APK" >&2
    exit 1
fi

echo "== Тип файла и контрольная сумма =="
file "$APK"
ls -lh "$APK"
sha256sum "$APK"

echo
echo "== Содержимое APK =="
unzip -l "$APK"

echo
echo "== Сведения о пакете (aapt dump badging) =="
aapt dump badging "$APK"

echo
echo "== Разрешения (aapt dump permissions) =="
aapt dump permissions "$APK"

echo
echo "== Проверка подписи (apksigner) =="
apksigner verify --verbose --print-certs "$APK" || true
