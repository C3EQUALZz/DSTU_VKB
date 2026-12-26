#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
cache=${TMPDIR:-/tmp}/astra8-gui
mkdir -p "$cache/debs"
packages="firefox-esr xvfb openbox xauth xdotool x11-apps x11vnc"
./lab admin "sudo apt-get --print-uris -y --no-install-recommends install $packages" > "$cache/plan"
grep "^'https://" "$cache/plan" | tr -d "'" | cut -d' ' -f1,2 > "$cache/files" || :
wc -l "$cache/files"
if test -s "$cache/files"; then
  (cd "$cache/debs"
   xargs -P 6 -n 2 bash -ec '
     [[ -s $2 ]] && exit 0
     curl -fsSL --retry 4 --connect-timeout 15 --max-time 300 "$1" -o "$2.tmp"
     mv "$2.tmp" "$2"
   ' download < "$cache/files"
   COPYFILE_DISABLE=1 tar --no-xattrs -cf - *.deb |
     "$OLDPWD/lab" admin 'sudo tar -xf - -C /var/cache/apt/archives')
fi
./lab admin "sudo env DEBIAN_FRONTEND=noninteractive apt-get -y --no-download  --no-install-recommends install $packages && firefox-esr --version"
