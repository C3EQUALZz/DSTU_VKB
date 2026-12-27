#!/usr/bin/env python3
"""Генерирует детерминированный словарь для демонстрации атаки -D.

Целевой пароль берётся из строки 05_dictionary.zip в passwords.tsv и
помещается в случайную позицию среди 25 000 посторонних кандидатов.
"""
import random
import sys
from pathlib import Path


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: make-wordlist.py <passwords.tsv> <out.txt>", file=sys.stderr)
        return 2

    spec = Path(sys.argv[1]).read_text(encoding="utf-8")
    out = Path(sys.argv[2])
    out.parent.mkdir(parents=True, exist_ok=True)

    target = None
    for line in spec.splitlines():
        if not line or line.startswith("#"):
            continue
        name, password, *_ = line.split("\t")
        if name == "05_dictionary.zip":
            target = password
            break
    if not target:
        print("05_dictionary.zip not found in spec", file=sys.stderr)
        return 1

    bases = [
        "password", "qwerty", "letmein", "dragon", "monkey", "football",
        "iloveyou", "admin", "welcome", "login", "pass", "master", "sunshine",
        "princess", "shadow", "superman", "michael", "trustno1", "hello",
        "freedom", "whatever", "qazwsx", "123456", "abc123", "kali", "linux",
        "docker", "archive", "zip", "secret", "student", "dstu", "rostov",
        "security", "hacker", "cracker", "fcrackzip", "compass", "winter",
        "summer", "autumn", "spring", "moscow", "russia", "sport", "music",
        "computer", "internet", "system", "server", "network", "matrix",
    ]
    suffixes = [
        "", "1", "12", "123", "1234", "12345", "2024", "2025", "2026",
        "!", "!!", "@", "#", "_1", "_2026", "-2026", "2026!",
    ]
    rng = random.Random(20261227)

    words = set()
    for base in bases:
        variants = {base, base.capitalize(), base.upper()}
        for v in variants:
            for suffix in suffixes:
                words.add(v + suffix)

    # Добираем объём детерминированными комбинациями слов и чисел.
    while len(words) < 25000:
        a = rng.choice(bases)
        b = rng.choice(bases)
        n = rng.randint(0, 999999)
        sep = rng.choice(["", "_", "-", "."])
        style = rng.randrange(3)
        if style == 0:
            words.add(f"{a}{sep}{b}{n}")
        elif style == 1:
            words.add(f"{a.capitalize()}{sep}{b.capitalize()}{n}")
        else:
            words.add(f"{a.upper()}{sep}{n}")

    words.discard(target)
    result = list(words)
    rng.shuffle(result)
    pos = rng.randrange(len(result) + 1)
    result.insert(pos, target)

    out.write_text("\n".join(result) + "\n", encoding="utf-8")
    print(f"wordlist: {len(result)} entries, target position: {pos + 1}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
