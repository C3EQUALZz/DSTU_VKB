#!/bin/bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
read -r DB_PASSWORD
[[ "$DB_PASSWORD" =~ ^[0-9a-f]{36}$ ]]
export NEEDRESTART_MODE=a
if ! test -s /var/cache/apt/archives/libllvm17t64*.deb; then apt-get -o Acquire::Retries=3 update -qq; fi
apt-get -o Acquire::Retries=3 install -y --no-install-recommends postgresql-16 perl libnss3 libatomic1 libnuma1 libglib2.0-0t64 locales
systemctl enable --now postgresql
cd /tmp
sudo -u postgres psql -v ON_ERROR_STOP=1 <<SQL
SELECT 'CREATE ROLE ksc LOGIN' WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname='ksc')\gexec
ALTER ROLE ksc WITH PASSWORD '$DB_PASSWORD';
SELECT 'CREATE DATABASE kav OWNER ksc' WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname='kav')\gexec
SELECT 'CREATE DATABASE iam OWNER ksc' WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname='iam')\gexec
SQL
for db in kav iam; do
    sudo -u postgres psql -d "$db" -c 'CREATE EXTENSION IF NOT EXISTS pgcrypto'
done
