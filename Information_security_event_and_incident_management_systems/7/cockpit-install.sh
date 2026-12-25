#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
./lab ws1 'apt-get --print-uris --no-install-recommends -y install cockpit' |
  sed -n "s/^'\(https:\/\/download.astralinux.ru\/[^']*\)' \([^ ]*\) .*/\1 \2/p" > "$tmp/list"
while read -r url file; do
  [[ $file != */* ]]
  echo "$file"
  curl -fsSL --connect-timeout 10 --retry-all-errors --retry 5 "$url" -o "$tmp/$file"
done < "$tmp/list"
if [[ -s "$tmp/list" ]]; then
  (cd "$tmp" && COPYFILE_DISABLE=1 tar --no-xattrs -cf - ./*.deb) |
    ./lab ws1 'sudo tar -xf - -C /var/cache/apt/archives'
fi
./lab ws1 'sudo apt-get --no-download --no-install-recommends install -y cockpit filebeat'
