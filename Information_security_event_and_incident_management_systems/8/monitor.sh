#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
./lab server 'sudo install -m 644 /dev/stdin /etc/systemd/system/lab8-monitor.service &&
  sudo systemctl daemon-reload && sudo systemctl enable --now lab8-monitor &&
  tmux list-panes -t siem-monitor' < practice/lab8-monitor.service
