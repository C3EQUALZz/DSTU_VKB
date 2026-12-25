#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
id=$(./lab server 'basename "$(cat ~/practice/current)"')
[[ $id =~ ^[0-9]{8}T[0-9]{6}Z$ ]]
out="evidence/$id"
mkdir "$out"
./lab server "cd ~/incidents/$id && tar -cf - ." | tar -xf - -C "$out"
(cd "$out" && shasum -a 256 -c SHA256SUMS)
