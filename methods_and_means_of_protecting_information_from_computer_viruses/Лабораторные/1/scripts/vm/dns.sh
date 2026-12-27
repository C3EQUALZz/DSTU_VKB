#!/bin/bash
set -u
ip -br a
ping -c1 -W2 10.211.55.1
ping -c1 -W2 1.1.1.1
iface=$(ip -4 route list default | awk '{print $5;exit}')
for server in 1.1.1.1 8.8.8.8 10.211.55.1 10.211.55.2; do
    resolvectl dns "$iface" "$server"
    if timeout 8 getent ahostsv4 archive.ubuntu.com; then
        echo "nameserver $server"
        printf 'network:\n  version: 2\n  ethernets:\n    lab:\n      nameservers:\n        addresses: [%s]\n' "$server" > /etc/netplan/90-lab-dns.yaml
        chmod 600 /etc/netplan/90-lab-dns.yaml
        curl -4 -sSI --max-time 10 http://archive.ubuntu.com/ubuntu/ | head -2
        exit 0
    fi
done
exit 1
