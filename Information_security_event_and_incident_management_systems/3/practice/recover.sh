#!/bin/bash
set -euo pipefail
cd ~/practice
d=$(cat active)
case_dir=$(cat current)
[[ $d =~ ^/tmp/lab3\.[a-zA-Z0-9]{8}$ && -O $d && ! -L $d ]]
test -s "$case_dir/isolated.txt"
cd "$d"
sha256sum --quiet -c "$case_dir/hashes.txt"
rm -- sim_file_{1..30}.txt{,.locked} eicar.com
rm -- sleep.pid nc.pid sim_c2.log
cd ~/practice
aide -c "$PWD/aide.conf" --check | tee "$case_dir/clean.txt"
sleep 1
sudo grep -aF "$d/" /var/log/inotify_tmp.log > "$case_dir/all.txt"
grep -c 'locked DELETE' "$case_dir/all.txt"
sudo systemctl stop lab3-watch
rm -- "$d/control.txt"
rmdir "$d"
rm -- active "$HOME/${d##*/}-probe"
echo "Removed $d"
