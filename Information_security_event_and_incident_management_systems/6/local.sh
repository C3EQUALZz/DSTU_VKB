#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
./lab ws1 'sudo bash -s' <<'SH' 2>&1 | tee evidence/local.txt
set -eu
systemctl get-default
ls -ld /opt/maxpatrol/*
ls -l /opt/maxpatrol/agent/agent.sh /usr/local/bin/siemctl
systemctl is-enabled maxpatrol-agent
systemctl is-active maxpatrol-agent
timeout 12 tail -n 1 -f /opt/maxpatrol/logs/events.log || test $? = 124
siemctl agent list
logger "TEST_EVENT: Проверка передачи событий в MaxPatrol SIEM"
sleep 2
tail -n 10 /var/log/syslog
systemctl stop maxpatrol-agent
systemctl is-active maxpatrol-agent || :
siemctl agent list
systemctl start maxpatrol-agent
systemctl is-active maxpatrol-agent
SH
