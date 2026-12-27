#!/usr/bin/env bash
# Проверяет пароль от архива и выводит его содержимое.
# Использование: scripts/check-archive.sh <archive.zip> <password>
set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "usage: $0 <archive.zip> <password>" >&2
    exit 2
fi

archive="$1"
password="$2"

unzip -P "$password" -t "$archive"
echo "--- содержимое ---"
unzip -P "$password" -p "$archive"
