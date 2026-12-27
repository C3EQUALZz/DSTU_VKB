#!/usr/bin/env bash
# Последовательно выполняет все учебные атаки fcrackzip.
# Скрипт не содержит паролей: они восстанавливаются из архивов.
set -euo pipefail

cd /lab

run() {
    echo
    echo "\$ $*"
    "$@"
}

echo "== 1. Цифровой пароль (8 цифр) =="
run fcrackzip -u -c 1 -l 8-8 archives/01_numeric.zip

echo
echo "== 2. Строчные латинские буквы (5 символов) =="
run fcrackzip -u -c a -l 4-5 archives/02_lowercase.zip

echo
echo "== 3. Заглавные, строчные буквы и цифры (4 символа) =="
run fcrackzip -u -c Aa1 -l 4-4 archives/03_mixed.zip

echo
echo "== 4. Спецсимвол @, буквы и цифры (4 символа) =="
run fcrackzip -u -c 'Aa1:@' -l 4-4 archives/04_special.zip

echo
echo "== 5. Атака по словарю =="
run fcrackzip -u -D -p wordlists/lab2.txt archives/05_dictionary.zip
