#!/bin/sh
set -eu
cd "$(dirname "$0")"
id=$(./lab server 'sudo cat /root/artifacts/latest')
echo "$id" | grep -Eq '^[0-9]{8}T[0-9]{6}Z$' || exit 1
mkdir -p evidence
dest="evidence/$id.tar.gz"
if [ -e "$dest" ]; then echo "$dest already exists" >&2; exit 1; fi
tmp=$(mktemp "evidence/.export.XXXXXX")
trap 'rm -f "$tmp"' EXIT
./lab server "sudo bash -ec 'cd /root/artifacts/$id; sha256sum -c --quiet SHA256SUMS >&2; tar -czf - .'" > "$tmp"
tar -tzf "$tmp" >/dev/null
mv "$tmp" "$dest"
shasum -a 256 "$dest" > "$dest.sha256"
cat "$dest.sha256"
