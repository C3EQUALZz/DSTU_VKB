#!/bin/bash
set -euo pipefail
p=$(cd "$(dirname "$0")" && pwd)
test "$(id -un)" = lab
umask 077
dir="$HOME/$(date -u +%Y%m%dT%H%M%SZ)"
mkdir "$dir"
cd "$dir"
echo "$dir"
echo "$dir" > "$HOME/latest-edu"
sudo auditctl -s | tee before
grep -qx 'enabled 1' before
sudo systemctl is-active auditd suricata rsyslog
sudo tail -30 /var/log/suricata/suricata.log | grep 'engine started'
date -u '+%m/%d/%Y %T' >start
date -u -Is
"$p/payload.sh" | tee files.txt
date -u -Is
"$p/http.sh" | tee requests.txt
date -u -Is
sudo nmap -sS -p 1-1024 127.0.0.1 | tee local.txt
"$p/access.sh" 2>&1 | tee access.txt
sleep 3
date -u '+%m/%d/%Y %T' >end
sudo auditctl -s | tee after
