#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
dir=${1:-evidence/latest}
mkdir -p "$dir"
./lab server 'sudo cat /var/log/ws1.log' > "$dir/remote.log"
./lab ws1 'sudo cat /var/log/auth.log' > "$dir/auth.log"
./lab ws1 'sudo cat /var/log/syslog' > "$dir/syslog"
docker compose exec -T logstash cat data/ws1.jsonl > "$dir/beats.jsonl"
wc -l "$dir"/*
