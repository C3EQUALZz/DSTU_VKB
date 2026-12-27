#!/bin/bash
set -eu
[ "${ACCEPT_KASPERSKY:-}" = yes ] || exit 2
if ! dpkg-query -W klnagent64 >/dev/null 2>&1; then dpkg -i /home/lab/klnagent*_"$(dpkg --print-architecture)".deb; fi
if ! systemctl is-active --quiet klnagent64; then
    export KLAUTOANSWERS=/run/agent.answers
    umask 077
    trap 'rm -f "$KLAUTOANSWERS"' EXIT
    cat > "$KLAUTOANSWERS" <<ANSWERS
EULA_ACCEPTED=1
KLNAGENT_AUTOINSTALL=1
KLNAGENT_SERVER=ksc-server
KLNAGENT_PORT=14000
KLNAGENT_SSLPORT=13000
KLNAGENT_USESSL=1
KLNAGENT_GW_MODE=1
KLNAGENT_VM_VDI=0
ANSWERS
    /opt/kaspersky/klnagent64/lib/bin/setup/postinstall.pl
fi
systemctl is-active klnagent64
