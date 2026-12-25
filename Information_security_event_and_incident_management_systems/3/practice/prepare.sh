#!/bin/bash
set -euo pipefail
umask 077
cd ~/practice
test ! -e active
test -z "$(ss -Hltn 'sport = :4444')"
d=$(mktemp -d /tmp/lab3.XXXXXXXX)
echo "$d" > active
echo "$d"
echo 'control' > "$d/control.txt"
echo "$d" > "$HOME/${d##*/}-probe"
cat > aide.conf <<CFG
database_in=file:$HOME/practice/base.db
database_out=file:$HOME/practice/new.db
$d/.* f p+u+g+s+sha256
CFG
aide -c "$PWD/aide.conf" --init
mv new.db base.db
aide -c "$PWD/aide.conf" --check
sudo systemd-run --unit=lab3-watch --collect \
    -p StandardOutput=append:/var/log/inotify_tmp.log \
    /usr/bin/inotifywait -m -r -e create,modify,delete \
    --format '%T %w%f %e' --timefmt '%F %T' /tmp
sleep 1
touch "$d/probe"
rm "$d/probe"
sleep 1
sudo grep -aF "$d/probe" /var/log/inotify_tmp.log
