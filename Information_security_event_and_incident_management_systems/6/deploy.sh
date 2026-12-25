#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
case ${1:-} in
  demo) nodes=ws1 ;;
  network) nodes="server ws1" ;;
  *) echo 'Usage: ./deploy.sh demo|network'; exit 2 ;;
esac
for node in $nodes; do
  COPYFILE_DISABLE=1 tar --no-xattrs -C practice -cf - . |
    ./lab "$node" 'sudo mkdir -p /opt/lab6 &&
      sudo tar -xf - -C /opt/lab6'
  ./lab "$node" "sudo bash /opt/lab6/setup $1"
done
