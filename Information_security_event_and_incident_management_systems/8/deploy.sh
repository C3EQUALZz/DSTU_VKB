#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
./lab server "sudo install -d -o root -g lab -m 750 /opt/maxpatrol/logs"
for node in server ws1; do
  file=10-siem.conf
  if [[ $node == ws1 ]]; then file=90-forward.conf; fi
  ./lab "$node" "sudo install -m 644 /dev/stdin /etc/rsyslog.d/$file &&
    sudo rsyslogd -N1 && sudo systemctl restart rsyslog &&
    systemctl is-active rsyslog" < "practice/$file"
done
./lab ws1 'sudo install -m 644 /dev/stdin /etc/systemd/system/maxpatrol-agent.service &&
  sudo systemctl daemon-reload && sudo systemctl enable --now maxpatrol-agent &&
  logger -t lab8 "forwarding check"' < practice/maxpatrol-agent.service
sleep 3
./lab server 'sudo ss -lunp | grep :514; tail -4 /opt/maxpatrol/logs/siem.log'
