#!/bin/bash
set -eu
cd /tmp/edu_payload
for i in {1..1000}; do
    dd if=/dev/urandom of="file_$i.bin" bs=1k count=1 \
       status=none conv=excl
    if (( i % 250 == 0 )); then echo "$i / 1000"; fi
done
find . -name 'file_*.bin' -printf '%s\n' |
    awk '{s+=$1} END{print NR,"files,",s,"bytes"}'
