#!/usr/bin/env bash
# Создаёт зашифрованные ZIP-архивы (ZipCrypto) из TSV-спецификации.
# Формат строки: имя_архива<TAB>пароль<TAB>имя_файла<TAB>содержимое_файла
set -euo pipefail

spec="${1:?usage: make-archives.sh <passwords.tsv> <out_dir>}"
out="${2:?usage: make-archives.sh <passwords.tsv> <out_dir>}"
payload_dir="$(mktemp -d)"
trap 'rm -rf "$payload_dir"' EXIT

mkdir -p "$out"

while IFS=$'\t' read -r archive password payload text; do
    [[ -z "${archive:-}" || "$archive" == \#* ]] && continue
    printf '%s\n' "$text" > "$payload_dir/$payload"
    # Фиксируем время, чтобы сборка была воспроизводимой.
    touch -t 202601010000 "$payload_dir/$payload"
    rm -f "$out/$archive"
    (cd "$payload_dir" && zip -q -X -j -P "$password" "$out/$archive" "$payload")
    echo "created $archive"
done < "$spec"
