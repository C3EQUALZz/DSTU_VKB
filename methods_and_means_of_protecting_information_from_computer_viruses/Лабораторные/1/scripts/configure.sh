#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[ "${ACCEPT_KASPERSKY:-}" = yes ] || { echo 'Review packages/license*.txt before setting ACCEPT_KASPERSKY=yes.'; exit 2; }
. ./.env
case "${1:-}" in
  db) ./lab server copy scripts/database.sh
      printf '%s\n' "$DB_PASSWORD" | ./lab server 'sudo bash database.sh' ;;
  server) ./lab server copy scripts/server.sh packages/ksc64*.deb
      printf '%s\n' "$DB_PASSWORD" | ./lab server 'sudo bash -c "read -r DB_PASSWORD; export DB_PASSWORD ACCEPT_KASPERSKY=yes; bash server.sh"' ;;
  admin) printf '%s\n' "$KSC_PASSWORD" | ./lab server 'sudo bash -c '\''read -r pw; /opt/kaspersky/ksc64/sbin/kladduser -n labadmin -p "$pw"'\''' ;;
  web) ./lab server copy scripts/web.sh packages/ksc-web*.deb
       ./lab server 'sudo env ACCEPT_KASPERSKY=yes bash web.sh' ;;
  client) ./lab client copy scripts/agent.sh packages/klnagent*amd64.deb
          ./lab client 'sudo env ACCEPT_KASPERSKY=yes bash agent.sh' ;;
  standalone) ./lab server copy scripts/standalone.sh
              ./lab server 'sudo env ACCEPT_KASPERSKY=yes bash standalone.sh' ;;
  *) exit 2 ;;
esac
