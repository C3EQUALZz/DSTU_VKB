#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
dir=$(mktemp -d)
url=https://github.com/osquery/osquery/releases/download/5.24.1
file=osquery_5.24.1-1.linux_amd64.deb
sum=c6a37aec1156712cce0fafeb01a3697a2b73a1863a2b39fc3473b07600aea68d
curl -fsSL --retry 3 "$url/$file" -o "$dir/$file"
echo "$sum  $dir/$file" | shasum -a 256 -c -
docker build --target offline -o "type=local,dest=$dir" .
ls -lh "$dir"
COPYFILE_DISABLE=1 tar --format ustar -cf - -C "$dir" . |
    ./lab server 'mkdir -p ~/packages && tar -xf - -C ~/packages'
echo "Local cache $dir"
