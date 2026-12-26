#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
./lab ws1 'cat /etc/ssh/ssh_host_ed25519_key.pub' |
  ./lab admin 'sed "s/^/192.168.56.11 /" > ~/ws1.pub'
./lab admin '
  logger -n 192.168.56.10 -P 514 -d -t lab8 REJECT_ADMIN
  ssh -o UserKnownHostsFile=~/ws1.pub -o StrictHostKeyChecking=yes \
      -o PreferredAuthentications=none -o BatchMode=yes \
      lab8-absent@192.168.56.11 true || test $? -eq 255' 2>&1 | grep "Permission denied"
./lab ws1 'bash -s' <<'GUEST'
set -eu
sudo cat /var/log/auth.log | grep 'sshd.*: Invalid user lab8-absent' | tail -1
for i in 1 2 3 4 5; do
  logger -p auth.info -t lab8-sshd \
    "TEST $i Failed password for demo from 192.0.2.40"
  sleep 1
done
logger -p auth.info -t lab8-sshd "TEST 6 Failed publickey for demo from 192.0.2.50"
logger -p auth.info -t lab8-pam "TEST 7 authentication failure rhost=192.0.2.50"
logger -p auth.info -t lab8-sshd "TEST 8 Accepted publickey for demo from 192.0.2.50"
sleep 1
sudo cat /var/log/auth.log | grep 'ws1 lab8-.*TEST' | tail -8
GUEST
./lab server 'log=/opt/maxpatrol/logs/siem.log
  if grep REJECT_ADMIN "$log"; then exit 1; fi
  echo "PASS: no REJECT_ADMIN in siem.log"
  grep -E "sshd.*: Invalid user lab8-absent|ws1 lab8-.*TEST" "$log" | tail -9'
