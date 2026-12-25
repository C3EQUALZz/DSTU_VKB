#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
id=$(./lab server 'basename "$(cat ~/latest-edu)"')
[[ $id =~ ^[0-9]{8}T[0-9]{6}Z$ ]]
mkdir -p "evidence/$id"
./lab server "cd ~/$id && tar -czf - ." |
    tar -xzf - -C "evidence/$id"
cd "evidence/$id"
shasum -a 256 -c SHA256SUMS
echo "$id"
