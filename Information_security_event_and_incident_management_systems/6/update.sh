#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
base=https://download.astralinux.ru/astra/frozen/1.8_x86-64/1.8.7
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
get() {
  mkdir -p "$tmp/$(dirname "$1")"
  curl -fsSL --retry 6 --retry-all-errors --connect-timeout 12 "$base/$1" -o "$tmp/$1"
}
if [[ ${1:-} == --cached ]]; then
  ./lab server 'sudo tar -cf - -C /srv/astra6 .' | tar -xf - -C "$tmp"
else
for repo in main-repository extended-repository; do
  path=$repo/dists/1.8_x86-64
  get "$path/InRelease"
  for c in main contrib non-free; do
    get "$path/$c/binary-amd64/Packages.gz"
  done
  echo "deb file:/srv/astra6/$repo 1.8_x86-64 main contrib non-free" \
    >> "$tmp/local.list"
done
fi
copy() {
  COPYFILE_DISABLE=1 tar --no-xattrs -C "$tmp" -cf - . |
    ./lab "$node" 'sudo mkdir -p /srv/astra6 &&
      sudo tar -xf - -C /srv/astra6 && sudo chmod 755 /srv/astra6'
}
for ((i=0; i<120; i++)); do
  if ./lab ws1 "systemctl is-active --quiet multi-user.target" 2>/dev/null; then break; fi
  sleep 5
done
for node in server ws1; do
  echo "=== $node ==="
  copy
  apt='sudo env DEBIAN_FRONTEND=noninteractive apt-get
    -o Dir::Etc::sourcelist=/srv/astra6/local.list
    -o Dir::Etc::sourceparts=- -o APT::Update::Error-Mode=any'
  apt=$(echo $apt)
  ./lab "$node" "$apt update"
  ./lab "$node" "$apt --print-uris -y --no-remove dist-upgrade" |
    sed -n "s|^'file:/srv/astra6/\([^']*\)'.*|\1|p" > "$tmp/files"
  if [[ -s $tmp/files ]]; then
    while read -r f; do get "$f"; done < "$tmp/files"
    copy
  fi
  ./lab "$node" "$apt -y --no-remove dist-upgrade && sudo dpkg --audit"
done
