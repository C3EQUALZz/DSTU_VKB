#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
id=$(date -u +%Y%m%dT%H%M%SZ)
dir=evidence/$id
mkdir "$dir"
exec > >(tee "$dir/test.txt") 2>&1
w() { ./lab ws1 "$1"; }
s() { ./lab server "$1"; }
expect() {
  result=$(s 'sudo siemctl agent list')
  echo "$result"
  grep -q " $1$" <<<"$result"
}
echo "Run $id"
log=/opt/maxpatrol/logs
w "sudo -u siemadmin test -w $log/events.log &&
   sudo -u siemadmin test ! -w /opt/maxpatrol/agent/agent.sh &&
   sudo -u siemadmin test ! -w /etc/systemd/system/maxpatrol-agent.service"
echo 'PASS permissions'
s 'sudo siemctl monitoring set Astra off'
expect Disabled
s 'sudo siemctl monitoring set Astra on'
expect Connected
trap 'w "sudo systemctl start maxpatrol-agent"' EXIT
w 'sudo systemctl stop maxpatrol-agent; siemctl agent list'
before=$(w "sudo wc -l $log/events.log")
w "logger -t lab6 'STOPPED $id'"
sleep 17
after=$(w "sudo wc -l $log/events.log")
[[ $before == "$after" ]]
echo "Unchanged: $after"
expect Stale
s "sudo grep -F 'STOPPED $id' $log/received.log"
w 'sudo systemctl start maxpatrol-agent'
trap - EXIT
sleep 6
expect Connected
w "logger -t lab6 'RESTORED $id'"
sleep 2
w "sudo cat $log/events.log" > "$dir/events.log"
w "sudo grep -F '$id' /var/log/syslog" > "$dir/local.log"
s "sudo cat $log/received.log" > "$dir/received.log"
s 'sudo cat /opt/maxpatrol/conf/monitor.json' > "$dir/monitor.json"
python3 verify.py "$dir"
(cd "$dir" && shasum -a 256 *.log monitor.json > SHA256SUMS)
