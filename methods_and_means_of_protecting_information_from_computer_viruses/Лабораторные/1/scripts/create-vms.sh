#!/bin/bash
# First provision on macOS only. Never reuse an existing VM or its credentials.
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
for tool in prlctl prl_disk_tool qemu-img ssh-keygen hdiutil shasum curl openssl; do
  command -v "$tool" >/dev/null || { echo "Не найдена утилита $tool" >&2; exit 1; }
done
if [[ -e .local/vm || -L .local/vm ]]; then
  echo 'Каталог .local/vm уже существует. Проверьте текущий стенд перед созданием нового.' >&2
  exit 1
fi
names=$(prlctl list -a -o name)
for vm in KSC-Server KSC-Client; do
  if grep -Eq "^[[:space:]]*$vm[[:space:]]*$" <<< "$names" || [[ -e "$HOME/Parallels/$vm.pvm" ]]; then
    echo "Машина $vm уже существует. Её настройки оставлены без изменений." >&2
    exit 1
  fi
done
printf 'test\n' | openssl passwd -6 -stdin >/dev/null || {
  echo 'Для seed.sh требуется OpenSSL с поддержкой passwd -6.' >&2
  exit 1
}
bash scripts/init.sh
mkdir .local/vm
cp scripts/vm/{attach,seed,dns}.sh .local/vm/
cd .local/vm
base=https://cloud-images.ubuntu.com/noble/current
image=noble-server-cloudimg-amd64.img
for file in SHA256SUMS "$image"; do
  curl -fL --proto '=https' --proto-redir '=https' --retry 3 "$base/$file" -o "$file"
done
grep 'noble-server-cloudimg-amd64\.img$' SHA256SUMS | shasum -a 256 -c -
ssh-keygen -q -t ed25519 -N '' -f id_lab
# Match the client network-config used in the report, keeping the server template intact.
bash seed.sh
sed -i '' 's/addresses: \[10.211.55.1\]/addresses: [1.1.1.1]/' Client/network-config
hdiutil makehybrid -o "$PWD/Client.iso" -ov -iso -joliet -default-volume-name cidata "$PWD/Client"

create_lab_machine() {
  local role=$1 size=$2 mac=$3 vm="KSC-$1"
  prlctl create "$vm" -d ubuntu --cpu-type x86 --no-hdd
  test -d "$HOME/Parallels/$vm.pvm" || {
    echo "Проверьте папку хранения $vm в Parallels. Ожидается ~/Parallels." >&2
    exit 1
  }
  prlctl set "$vm" --device-set net0 --mac "$mac"
  prl_disk_tool create --hdd "$PWD/$vm.hdd" --size "$size" --alloc-policy sparse
  qemu-img convert -f qcow2 -O raw -n -S 4096 "$image" "$vm.hdd"/*.hds
  bash attach.sh "$role"
}
create_lab_machine Server 64G 001C42D8967B
create_lab_machine Client 32G 001C42D592F4
echo 'Дождитесь загрузки обеих машин, затем выполните ./check.sh network из папки работы.'
