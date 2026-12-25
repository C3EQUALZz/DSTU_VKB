#!/bin/bash
set -euo pipefail
cd ~/practice
d=$(cat active)
cfg=$PWD/aide.conf
cd "$(cat current)"
ps -o pid,comm,args -p "$(cat "$d/"{sleep,nc}.pid | paste -sd,)" \
    | tee ps.txt
sudo ss -ltnp 'sport = :4444' | tee ss.txt
sudo lsof -nP -iTCP:4444 -sTCP:LISTEN | tee lsof.txt
sudo osqueryi --line "select pid,name,cmdline from processes
 where cmdline like 'badproc_sim %';" | tee process.txt
sudo osqueryi --line "select pid,address,port from listening_ports
 where address='127.0.0.1' and port=4444;" | tee port.txt
grep -q badproc_sim process.txt
grep -q 4444 port.txt
rc=0
aide -c "$cfg" --check > aide.txt || rc=$?
echo "AIDE exit=$rc"
head -12 aide.txt
test "$rc" = 1
sudo grep -aF "$d/" /var/log/inotify_tmp.log > inotify.txt
count=$(grep -c 'locked CREATE' inotify.txt)
echo "Copies created: $count"
test "$count" = 30
sudo ausearch --input-logs -k tmp_watch -f "$d/" --raw > tmp.raw
sudo /sbin/aureport -f -if tmp.raw > files.txt
sudo ausearch --input-logs -k home_watch -f "$HOME/${d##*/}-probe" \
    --raw > home.raw
grep -m1 'sim_file_1.txt.locked' tmp.raw
wc -l tmp.raw home.raw
(cd "$d" && sha256sum sim_file_* control.txt) > hashes.txt
for f in "$d"/sim_file_*.txt; do
    base64 -d "$f.locked" | cmp - "$f"
done
cp "$d"/sim_file_1.txt{,.locked} .
wc -l hashes.txt
