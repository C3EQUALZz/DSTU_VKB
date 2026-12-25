#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-}" in
  server|ws1)
    if [[ $1 == server ]]; then file=10-receive.conf; else file=90-maxpatrol.conf; fi
    ./lab "$1" "sudo install -m 644 /dev/stdin /etc/rsyslog.d/$file &&
      sudo rsyslogd -N1 && sudo systemctl enable rsyslog &&
      sudo systemctl restart rsyslog && systemctl is-active rsyslog" < "practice/$file"
    ;;
  filebeat)
    ./lab ws1 'cd /etc/filebeat || exit 1
      sudo cp -n filebeat.yml filebeat.yml.orig &&
      sudo install -m 600 /dev/stdin filebeat.yml &&
      sudo filebeat test config && sudo filebeat test output &&
      sudo systemctl enable filebeat && sudo systemctl restart filebeat' < practice/filebeat.yml
    ;;
  *) echo 'Usage: ./deploy.sh server|ws1|filebeat' >&2; exit 2 ;;
esac
