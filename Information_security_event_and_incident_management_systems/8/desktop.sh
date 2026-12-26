#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
./lab admin 'cat > ~/brute_force_report.pdf' < evidence/latest/brute_force_report.pdf
./lab admin 'cat > ~/desktop.sh &&
  sudo systemctl stop lab8-desktop.service 2>/dev/null || :
  sudo systemd-run --unit=lab8-desktop --uid=lab --collect \
    /bin/bash /home/lab/desktop.sh' < practice/desktop.sh
