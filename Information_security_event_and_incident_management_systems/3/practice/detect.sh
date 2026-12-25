#!/bin/bash
set -euo pipefail
cd ~/practice
d=$(cat active)
./test-eicar.sh "$d" | tee scan.txt
grep -q FOUND scan.txt
case_dir=$(./incident_create.sh 'EICAR + file copies' medium "$d")
echo "$case_dir" > current
cp scan.txt aide.conf base.db "$case_dir/"
cat "$case_dir/open.json"
echo
sudo systemd-run --unit=lab3-sim --uid=lab --collect \
    -p ExitType=cgroup -p RuntimeMaxSec=1200 \
    "$PWD/sim_malware.sh" "$d"
for i in {1..90}; do
    test -s "$d/nc.pid" && break
    sleep 1
done
sudo journalctl -u lab3-sim -b --no-pager | tee "$case_dir/run.log"
test -s "$d/nc.pid"
