#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tag="LAB7-$(date -u +%Y%m%dT%H%M%SZ)"
mkdir -p evidence
exec > >(tee evidence/test.txt) 2>&1
echo "$tag"
./lab ws1 'systemctl is-active rsyslog filebeat'
send() { ./lab ws1 "logger -p $1.notice -t audit7 '$tag-$2'"; }
received() { ./lab server "sudo grep -Fq '$tag-$1' /var/log/ws1.log"; }
send user before
received before
echo "UDP 514: before received"
restore() { ./lab server 'sudo systemctl start syslog.socket rsyslog'; }
trap restore EXIT
./lab server 'sudo systemctl stop syslog.socket rsyslog && ! ss -lunH | grep -q ":514 "'
echo "UDP 514: stopped"
send auth gap
restore
trap - EXIT
send user after
received after
echo "UDP 514: restored"
for i in {1..20}; do
  n=$(docker compose exec -T logstash grep -Fc "$tag" data/ws1.jsonl || true)
  if [[ $n -ge 3 ]]; then break; fi
  sleep 2
done
./export.sh evidence/latest
python3 verify.py evidence/latest "$tag"
