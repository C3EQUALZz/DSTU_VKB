#!/bin/bash
set -euo pipefail
export LC_ALL=C
cd "$(cat "$HOME/latest-edu")"
read -r sd st <start
read -r ed et <end
sd=$(date -d "$sd" +%D)
ed=$(date -d "$ed" +%D)
sudo env LC_ALL=C ausearch --input-logs -ts "$sd" "$st" -te "$ed" "$et" \
    -m SYSCALL --raw >audit.raw
sudo aureport -if audit.raw -k --summary >keys.txt
for k in temp_payload passwd_changes group_changes shadow_changes \
    shadow_read exec_calls sudo_exec
do
    sudo ausearch -if audit.raw -k "$k" --raw |
        grep '^type=SYSCALL' >"$k.txt" || echo "Check $k"
done
sudo tail -200 /var/log/suricata/fast.log >fast.log
sudo jq -c 'select(.event_type=="alert" or .event_type=="http")' \
    /var/log/suricata/eve.json >eve.json
sudo tail -100 /var/log/edu_incidents.log >notices.log
for unit in auditd suricata; do
    sudo journalctl -u "$unit" -n 200 --no-pager >"$unit.log"
done
sudo journalctl --since '5 minutes ago' --no-pager |
    grep -E 'edu-|suricata|auditd' >recent.log || true
sudo journalctl -t edu-check --no-pager >marker.log
sudo auditctl -l >rules.txt
sudo tail -40 /var/log/suricata/suricata.log >engine.log
cp ~/run.log ~/setup.log .
sudo journalctl -u suricata -u auditd --since \
    "$(date -d "$sd" +%F) $st" --until \
    "$(date -d "$ed" +%F) $et" --no-pager >window.log
cat keys.txt
wc -l *.txt
sha256sum -- *.log *.txt *.json audit.raw before after start end \
    >SHA256SUMS
sha256sum -c SHA256SUMS
