#!/bin/bash
set -euo pipefail
cd ~/practice
d=$(cat active)
[[ $d == /tmp/lab3.???????? && -O $d && ! -L $d ]]
cd "$(cat current)"
test -s hashes.txt
test -s port.txt
sleep_pid=$(cat "$d/sleep.pid")
nc_pid=$(cat "$d/nc.pid")
for p in "$nc_pid" "$sleep_pid"; do
    [[ $p =~ ^[1-9][0-9]*$ ]]
    [[ $(readlink "/proc/$p/cwd") == "$d" ]]
done
[[ $(readlink "/proc/$nc_pid/exe") == "$(readlink -f /usr/bin/nc)" ]]
test "$(ps -p "$sleep_pid" -o comm=)" = sleep
sudo grep -aF 'local_test' /var/log/osquery/osqueryd.results.log \
    | grep -F "$nc_pid" > scheduled.txt
kill "$nc_pid" "$sleep_pid"
sleep 1
test -z "$(ss -Hltn 'sport = :4444')"
echo "Port 4444 closed"
date -u > isolated.txt
ip -br link show eth1 | tee -a isolated.txt
grep -q DOWN isolated.txt
