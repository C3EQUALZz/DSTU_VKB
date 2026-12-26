#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
COPYFILE_DISABLE=1 tar --no-xattrs -C practice -cf - \
  events.py generate_bruteforce_report.py pane.py siem_dashboard.sh |
  ./lab server 'tar -xf - &&
    chmod +x generate_bruteforce_report.py siem_dashboard.sh &&
    ls -l *.py *.sh &&
    ~/venv/bin/python ~/generate_bruteforce_report.py &&
    cat incidents.csv'
mkdir -p evidence/latest
./lab server 'tar -cf - brute_force* details.csv incidents.csv \
  -C /opt/maxpatrol/logs siem.log' | tar -xf - -C evidence/latest
./lab ws1 'sudo cat /var/log/auth.log | grep -E "ws1 lab8-.*TEST|sshd.*: Invalid user lab8-absent" | tail -9' \
  > evidence/latest/auth.log
