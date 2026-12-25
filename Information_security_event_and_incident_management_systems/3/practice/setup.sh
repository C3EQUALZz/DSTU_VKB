#!/bin/bash
set -euo pipefail
cd ~/practice
sudo systemctl enable --now auditd rsyslog
sudo install -m 640 99-lab.rules /etc/audit/rules.d/
sudo augenrules --load
sudo systemctl restart auditd
sudo auditctl -l | grep '_watch'
sudo test -s /var/log/audit/audit.log
logger -t lab3 'Log check'
sleep 1
sudo journalctl -t lab3 -n 1 --no-pager
sudo grep -a 'lab3.*Log check' /var/log/syslog | tail -1
sudo install -m 644 osquery.conf /etc/osquery/
sudo systemctl enable --now osqueryd
systemctl is-active auditd rsyslog osqueryd
