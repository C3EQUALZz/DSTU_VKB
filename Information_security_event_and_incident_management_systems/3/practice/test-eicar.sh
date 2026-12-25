#!/bin/bash
set -euo pipefail
umask 077
cd "$1"
[[ $PWD == /tmp/lab3.* && -O . ]]
set -C
sample='X5O!P%@AP[4\PZX54(P^)7CC)7}'
sample+='$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*'
printf '%s' "$sample" > eicar.com
wc -c eicar.com
sha256sum eicar.com
clamscan -V
rc=0
clamscan -d "$HOME/practice/eicar.hdb" eicar.com || rc=$?
echo "clamscan exit=$rc"
test "$rc" = 1
