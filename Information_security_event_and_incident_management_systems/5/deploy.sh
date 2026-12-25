#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
case ${1:-siem-server} in
  siem-server|siem-server.nc) ;;
  *) exit 2 ;;
esac
COPYFILE_DISABLE=1 tar --no-xattrs -C practice -cf - . |
  ./lab server 'sudo mkdir -p /opt/lab5 && sudo tar -xf - -C /opt/lab5'
./lab server "sudo bash /opt/lab5/setup ${1:-siem-server}"
