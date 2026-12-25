#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
systemctl enable --now auditd rsyslog
mkdir -p /var/log/journal
systemd-tmpfiles --create --prefix /var/log/journal
systemctl restart systemd-journald
journalctl --flush
cat /etc/systemd/journald.conf.d/lab.conf

# The directory must exist before auditd loads its watch.
echo 'd /tmp/edu_payload 0700 lab lab -' \
    >/etc/tmpfiles.d/edu-payload.conf
systemd-tmpfiles --create /etc/tmpfiles.d/edu-payload.conf
test ! -L /tmp/edu_payload
install -m 600 99-education.rules /etc/audit/rules.d/
augenrules --load
auditctl -s
auditctl -l | grep -v parsec-

cfg=/etc/suricata/suricata.yaml
install -D -m 644 education.rules \
    /etc/suricata/rules/education.rules
test -e "$cfg.before-edu" || cp -p "$cfg" "$cfg.before-edu"
if ! grep -q '^  - /etc/suricata/rules/education.rules$' "$cfg"
then
    sed -i '/^rule-files:/a\  - /etc/suricata/rules/education.rules' "$cfg"
fi
if ! test -f /etc/suricata/rules/suricata.rules; then
    sed -i '/^  - suricata\.rules$/d' "$cfg"
fi
grep -A2 '^rule-files:' "$cfg"
suricata -T -c "$cfg"
install -D -m 644 lo.conf \
    /etc/systemd/system/suricata.service.d/lo.conf
systemctl daemon-reload
systemctl enable suricata
log=/var/log/suricata/suricata.log
pos=$(stat -c %s "$log")
systemctl restart suricata
for i in {1..60}; do
    tail -c "+$((pos+1))" "$log" | grep 'engine started' && break
    sleep 1
done
tail -c "+$((pos+1))" "$log" | grep 'engine started'
tail -c "+$((pos+1))" "$log" | grep '1 rules successfully loaded'
test -f /var/log/suricata/fast.log
install -m 644 30-edu.conf /etc/rsyslog.d/
rsyslogd -N1
systemctl restart rsyslog
systemctl is-active auditd systemd-journald suricata rsyslog
logger -t edu-check "LAB4 $(date -u +%FT%TZ)"
sleep 2
tail -1 /var/log/edu_incidents.log
sync
