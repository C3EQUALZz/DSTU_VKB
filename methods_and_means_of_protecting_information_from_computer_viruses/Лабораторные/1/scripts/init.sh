#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
umask 077
mkdir -p packages .local
if [ ! -e .env ]; then
  printf 'DB_PASSWORD=%s\nKSC_PASSWORD=Kl7!%s\n' "$(openssl rand -hex 18)" "$(openssl rand -hex 6)" > .env
fi
