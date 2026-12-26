#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
base=https://download.astralinux.ru/astra/frozen/1.8_x86-64/1.8.7
tmp=$(mktemp -d)
for repo in main-repository extended-repository; do
  path=$repo/dists/1.8_x86-64
  for f in InRelease {main,contrib,non-free}/binary-amd64/Packages.gz; do
    mkdir -p "$tmp/$(dirname "$path/$f")"
    curl -fsSL --retry 4 "$base/$path/$f" -o "$tmp/$path/$f"
  done
  echo "deb file:/srv/astra8/$repo 1.8_x86-64 main contrib non-free" \
    >> "$tmp/local.list"
done
for node in server ws1; do
  COPYFILE_DISABLE=1 tar --no-xattrs -C "$tmp" -cf - . |
    ./lab "$node" 'sudo mkdir -p /srv/astra8 &&
      sudo tar -xf - -C /srv/astra8 && sudo chmod 755 /srv/astra8'
  ./lab "$node" 'sudo apt-get -o Dir::Etc::sourcelist=/srv/astra8/local.list \
    -o Dir::Etc::sourceparts=- -o APT::Update::Error-Mode=any update'
done
./lab ws1 'sudo apt-get -y --no-download install auditd rsyslog &&
  sudo systemctl enable --now auditd rsyslog && systemctl is-active auditd rsyslog'
./lab server 'sudo apt-get -y --no-download install python3 python3-pip \
  python3-venv tmux python3-pandas python3-matplotlib python3-dateutil &&
  python3 -m venv --system-site-packages ~/venv &&
  ~/venv/bin/pip install --no-index pandas matplotlib python-dateutil'
