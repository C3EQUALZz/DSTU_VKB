#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
umask 077
mkdir -p .local
tunnel_pid=""
close_tunnel() {
    if [ -n "$tunnel_pid" ]; then kill "$tunnel_pid" 2>/dev/null || true; fi
}
trap close_tunnel EXIT
./lab server tunnel &
tunnel_pid=$!
for i in {1..100}; do
    kill -0 "$tunnel_pid" || { echo "Не удалось подключиться к KSC-Server. Проверьте запуск машины и доступность локальных портов."; exit 1; }
    if nc -z 127.0.0.1 18080 2>/dev/null; then break; fi
    sleep 1
done
sleep 1
kill -0 "$tunnel_pid" || exit 1
pins=""
for port in 18080 14444 19050; do
    pem=$(openssl s_client -connect "127.0.0.1:$port" -servername ksc-server </dev/null 2>/dev/null || true)
    pin=$(printf '%s\n' "$pem" | openssl x509 -pubkey -noout | openssl pkey -pubin -outform DER |
        openssl dgst -sha256 -binary | openssl base64 -A) || { echo "Служба KSC пока недоступна на порту $port"; exit 1; }
    pins="${pins:+$pins,}$pin"
done
if [ "${1:-}" = --check ]; then echo "Три сертификата успешно прочитаны по SSH."; exit 0; fi
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
    --user-data-dir="$PWD/.local/chrome" --no-first-run --no-default-browser-check \
    --host-resolver-rules="MAP ksc-server:8080 127.0.0.1:18080, MAP ksc-server:4444 127.0.0.1:14444, MAP ksc-server:9050 127.0.0.1:19050" \
    --proxy-bypass-list="ksc-server;localhost;127.0.0.1" \
    --ignore-certificate-errors-spki-list="$pins" https://ksc-server:8080
