#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
./lab ws1 'sudo bash -s' <<'SH' 2>&1 | tee evidence/rights.txt
set -eu
systemctl show maxpatrol-agent -p User -p ProtectSystem -p NoNewPrivileges
ps -o user,pid,args -p "$(systemctl show -p MainPID --value maxpatrol-agent)"
ls -l /opt/maxpatrol/{logs/events.log,agent/agent.sh}
sudo -u siemadmin test -w /opt/maxpatrol/logs/events.log
echo 'events.log: writable'
sudo -u siemadmin test ! -w /opt/maxpatrol/agent/agent.sh
echo 'agent.sh: not writable'
logger "TEST_EVENT: Проверка передачи событий в MaxPatrol SIEM"
sleep 2
tail -n 10 /var/log/syslog
SH
./lab server 'sudo bash -s' <<'SH' 2>&1 | tee evidence/server.txt
set -eu
ss -lntp 'sport = :1514'
ss -nt 'sport = :1514'
cat /opt/maxpatrol/conf/monitor.json
siemctl agent list
tail -6 /opt/maxpatrol/logs/received.log
SH
