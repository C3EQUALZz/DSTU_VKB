#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
probe() {
  ./lab server 'python3 pane.py maxpatrol-agent'
}
probe
trap './lab ws1 "sudo systemctl start maxpatrol-agent"' EXIT
./lab ws1 'sudo systemctl stop maxpatrol-agent; systemctl is-active rsyslog'
sleep 26
probe
./lab ws1 'sudo systemctl start maxpatrol-agent; systemctl is-active maxpatrol-agent'
trap - EXIT
sleep 8
probe
