#!/bin/bash
set -euo pipefail
d=$(mktemp -d)
printf 'EDU\n' >"$d/index.html"
log=/var/log/suricata/fast.log
out=/var/log/edu_incidents.log
a=$(sudo stat -c %s "$log")
b=$(sudo stat -c %s "$out")
python3 -u -m http.server 8080 --bind 127.0.0.1 \
    --directory "$d" >"$d.http" 2>&1 &
pid=$!
trap 'kill "$pid" || true; wait "$pid" || true' EXIT
sleep 2
kill -0 "$pid"
date -u -Is
rc=0
timeout 13s bash -ec '
while true; do
    curl -fsS -A "BadBot/1.0" -o /dev/null \
        -w "HTTP %{http_code} port %{local_port}\n" \
        http://127.0.0.1:8080/
    sleep 5
done' || rc=$?
echo "timeout exit=$rc"
test "$rc" = 124
sleep 2
cat "$d.http"
sudo tail -c "+$((a+1))" "$log" | grep -aF '[1:1000001:1]'
sudo tail -c "+$((b+1))" "$out" | grep -aF '[1:1000001:1]'
