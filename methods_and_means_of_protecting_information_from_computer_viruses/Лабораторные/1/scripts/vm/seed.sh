#!/bin/bash
set -eu
cd "$(dirname "$0")"
umask 077
for role in Server Client; do
    case $role in
      Server) ip=201; mac='00:1c:42:d8:96:7b'; name=ksc-server ;;
      Client) ip=202; mac='00:1c:42:d5:92:f4'; name=ksc-client ;;
    esac
    mkdir -p "$role"
    test -s "$role.pass" || openssl rand -hex 12 > "$role.pass"
    printf 'instance-id: %s-1\nlocal-hostname: %s\n' "$name" "$name" > "$role/meta-data"
    cat > "$role/user-data" <<CLOUD
#cloud-config
hostname: $name
manage_etc_hosts: false
users:
  - name: lab
    groups: [sudo]
    shell: /bin/bash
    sudo: ALL=(ALL) NOPASSWD:ALL
    lock_passwd: false
    passwd: $(openssl passwd -6 -stdin < "$role.pass")
    ssh_authorized_keys:
      - $(cat id_lab.pub)
ssh_pwauth: false
disable_root: true
timezone: Europe/Moscow
growpart:
  mode: auto
  devices: ['/']
resize_rootfs: true
bootcmd:
  - [cloud-init-per, once, ksclabhosts, sh, -c, "echo '10.211.55.201 ksc-server ksc-server.lab' >> /etc/hosts; echo '10.211.55.202 ksc-client ksc-client.lab' >> /etc/hosts"]
CLOUD
    cat > "$role/network-config" <<NET
version: 2
ethernets:
  lab:
    match:
      macaddress: "$mac"
    dhcp4: false
    addresses: [10.211.55.$ip/24]
    routes:
      - to: default
        via: 10.211.55.1
    nameservers:
      addresses: [10.211.55.1]
NET
    hdiutil makehybrid -o "$PWD/$role.iso" -iso -joliet -default-volume-name cidata "$PWD/$role"
done
