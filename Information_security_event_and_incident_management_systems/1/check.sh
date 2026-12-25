#!/bin/sh
set -eu
cd "$(dirname "$0")"
nodes="server ws1"
if [ "${1:-}" = three ]; then
    export COMPOSE_PROFILES=three
    nodes="$nodes admin"
fi
for name in $nodes; do
    echo "== $name =="
    result=$(docker compose exec -T "$name" node 'sudo bash -c "$(cat)"' <<'GUEST'
set -eu
. /etc/os-release
test "$ID" = astra
test "$(cat /proc/1/comm)" = systemd
echo "$NAME $VERSION_ID / $(uname -r) / $(hostname)"
ip -br -4 addr show dev eth1
df -h /
for unit in auditd rsyslog ssh systemd-journald lab-node; do
    systemctl is-active --quiet "$unit" || { systemctl status "$unit"; exit 1; }
done
file=$(mktemp /tmp/labcheck.XXXXXX)
key="lab_${file##*.}"
auditctl -w "$file" -p wa -k "$key"
trap 'auditctl -W "$file" -p wa -k "$key"; rm -f "$file"' EXIT
echo "$key" >>"$file"
logger -p auth.info -t lab-check "$key"
for n in {1..10}; do
    if grep -Fq "$key" /var/log/auth.log &&
        journalctl -t lab-check -n 10 --no-pager | grep -Fq "$key" &&
        ausearch --input-logs -k "$key" -m SYSCALL --raw 2>/dev/null | grep -Fq "name=\"$file\""; then
        ausearch --input-logs -k "$key" -m SYSCALL --raw | grep -F "name=\"$file\"" | cut -d " " -f 1-4
        echo 'PASS systemd / auditd / journald / rsyslog / ssh'
        exit 0
    fi
    sleep 1
done
echo "FAIL $key" >&2
exit 1
GUEST
    ) || { echo "$result"; exit 1; }
    echo "$result"
    echo "$result" | grep -q '^PASS systemd'
done
docker compose exec -T server node 'ping -c 2 -W 3 10.10.0.2'
docker compose exec -T ws1 node 'ping -c 2 -W 3 10.10.0.1'
if [ "${1:-}" = three ]; then
    docker compose exec -T admin node 'ping -c 2 -W 3 192.168.56.10 && ping -c 2 -W 3 192.168.56.11'
    docker compose exec -T server node 'ping -c 2 -W 3 10.10.0.3'
    docker compose exec -T server node 'ping -c 2 -W 3 192.168.56.12'
fi
echo 'PASS network'
