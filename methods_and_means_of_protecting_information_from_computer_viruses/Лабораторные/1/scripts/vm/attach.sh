#!/bin/bash
set -eu
cd "$(dirname "$0")"
case "$1" in
  Server) mem=6144; arch=amd64 ;;
  Client) mem=3072; arch=amd64 ;;
  *) exit 1 ;;
esac
vm=KSC-$1
dir="$HOME/Parallels/$vm.pvm"
grep "$arch.img$" SHA256SUMS | sed "s/noble-server-cloudimg-arm64.img/resume.img/" | shasum -a 256 -c -
test ! -e "$dir/$vm.hdd"
mv "$vm.hdd" "$dir/"
cp "$1.iso" "$dir/seed.iso"
prlctl set "$vm" --memsize "$mem" --isolate-vm on
prlctl set "$vm" --device-add hdd --image "$dir/$vm.hdd" --iface sata
prlctl set "$vm" --device-set cdrom0 --image "$dir/seed.iso" --connect
prlctl set "$vm" --device-add serial --output "$dir/boot.log" || true
prlctl set "$vm" --device-bootorder 'hdd0 cdrom0'
prlctl start "$vm"
