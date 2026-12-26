#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
case ${1:-view} in
  first) key=ctrl+Home ;;
  last) key=ctrl+End ;;
  view) key=Escape ;;
  *) exit 2 ;;
esac
./lab admin "export DISPLAY=:8
  xdotool key $key; sleep 2; xwd -root -silent" |
  xwdtopnm | pnmtopng > "evidence/screenshots/firefox-${1:-view}.png"
