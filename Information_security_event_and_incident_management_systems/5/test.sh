#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p evidence
log=$(mktemp evidence/test.XXXXXX)
./lab server 'sudo bash -s' < practice/test 2>&1 | tee "$log"
run=$(awk '/^PASS [0-9]{8}T[0-9]{6}Z$/ {print $2}' "$log")
[[ "$run" =~ ^[0-9]{8}T[0-9]{6}Z$ ]]
mkdir "evidence/$run"
mv "$log" "evidence/$run/test.txt"
./lab server "sudo tar -C /opt/maxpatrol/data/$run -cf - ." |
    tar -xf - -C "evidence/$run"
(cd "evidence/$run" && shasum -a 256 -c SHA256SUMS)
