#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-all}" in
  machines)
    for name in KSC-Server KSC-Client; do
      prlctl list -i "$name" | grep -E '^(Name:|State:|OS:|BIOS type:|  cpu |  memory |  hdd0 |  net0 )' | sed -E "s/image='[^']+' //g"
      echo
    done ;;
  network)
    for node in server client; do
      ./lab "$node" 'hostname; . /etc/os-release; echo "$PRETTY_NAME"; uname -rm; grep CONFIG_FANOTIFY /boot/config-$(uname -r); ip -br -4 addr show scope global'
    done
    ./lab client 'ping -c 3 ksc-server' ;;
  server)
    ./lab server 'hostname; pg_isready; dpkg-query -W ksc64 ksc-web-console postgresql-16; for u in kladminserver_srv klnagent_srv kliam_srv KSCWebConsole; do echo "$u   $(systemctl is-active "$u")"; done; ss -ltn | grep -E "(:13000|:13299|:8080|:4444)\s" | head -8' ;;
  agent)
    ./lab client 'hostname; sudo /opt/kaspersky/klnagent64/bin/klnagchk' ;;
  kes-server|kes-client)
    # --app-info can return a nonzero status even with file protection running.
    # Check the reported service and component states directly.
    result=0
    info=$(./lab "${1#kes-}" 'hostname; dpkg-query -W kesl; systemctl is-active kesl; sudo /opt/kaspersky/kesl/bin/kesl-control --app-info' | sed -E 's/ +/ /g;s/ $//') || result=$?
    printf '%s\n' "$info" | grep -E '^ksc-|^kesl|^active|^inactive|^Name:|^Version:|^Policy:|^Application |^Kaspersky Endpoint Security license|^Last release|^Kaspersky Security Network usage|^File Threat Protection|^Last run date'
    if [ "$result" != 0 ] && [ "$result" != 74 ]; then exit "$result"; fi
    for state in active 'Application status: OK' 'Application license information: The key is valid' 'Application databases loaded: Yes' 'File Threat Protection: Available and running'; do
      printf '%s\n' "$info" | grep -Fx "$state" >/dev/null || exit 1
    done
    ;;
  kes)
    failed=0
    for node in server client; do
      "$0" "kes-$node" || failed=1
    done
    exit "$failed" ;;
  all)
    for step in machines network server agent kes; do "$0" "$step"; done ;;
  *) exit 2 ;;
esac
