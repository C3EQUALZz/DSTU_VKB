#!/bin/bash
set -euo pipefail
[ "${ACCEPT_KASPERSKY:-}" = yes ] || exit 2
cd '/var/opt/kaspersky/klnagent_srv/1093/.working/share_srv/PkgInst/KESL 12.5 Ubuntu'
installer=kesl_12.5.0-1569_amd64.sh
ls -lh "$installer"
marker=$(grep -an '^CCFAFCA1-F619-4618-B8C1-107EF7694A0C-ARCHIVE:$' "$installer" | cut -d : -f1 | tail -1)
test -n "$marker"
tail -n +"$((marker + 1))" "$installer" | tar -tzf - > /run/ksc-archive.list
grep -E 'kesl_.*amd64.deb|autoinstall.ini' /run/ksc-archive.list
bash "$installer"
