#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
./lab server 'set -e
  cd /opt/maxpatrol/logs
  if test -f siem.log; then
    sudo mv siem.log "siem-$(date +%s%N).log"
    sudo systemctl kill -s HUP --kill-who=main rsyslog
  fi
  sudo timeout 150 tcpdump -ni eth1 -A -c 1 \
    "src 192.168.56.12 and udp dst port 514"' > evidence/filter.txt 2>&1 &
capture=$!
for i in {1..60}; do
  if grep -q 'listening on eth1' evidence/filter.txt; then break; fi
  sleep 1
done
./test.sh 2>&1 | tee evidence/test.txt
wait "$capture"
grep -a REJECT_ADMIN evidence/filter.txt
./report.sh 2>&1 | tee evidence/report.txt
