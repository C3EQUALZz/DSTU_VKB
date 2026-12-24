"""Сверка исполняемых файлов Rust и ARM64 на одинаковых битах. Python 3.10+."""

import csv
import os
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RUST = ROOT / "target/debug/crc-lab"
ASM = ROOT / "target/crc-asm"
SEED = "6"


def run(binary, *args, valid=True):
    process = subprocess.run(
        [binary, *args],
        text=True,
        capture_output=True,
        check=False,
        env={**os.environ, "RUST_LOG": "off"},
    )
    if not valid and process.returncode != 2:
        raise ValueError(
            f"{binary.name} при вводе {args} вернул {process.returncode} вместо 2"
        )
    if process.returncode != 0 and valid:
        raise RuntimeError(f"{binary.name} завершился с ошибкой {process.stderr}")
    return process.stdout.splitlines()


def compare(bits=None, alternative=False):
    params = ["--bits", bits] if bits is not None else ["--seed", SEED]
    if alternative:
        params.append("--degree-30")
    rust = list(csv.DictReader(run(RUST, "--tsv", *params), delimiter="\t"))
    message = bits if bits is not None else rust[0]["message"]
    output = run(ASM, "27-30" if alternative else "all", message, str(len(message)))
    asm = list(csv.DictReader(output[1:], delimiter="\t"))
    numbers = [27] if alternative else list(range(1, 31))
    if output[0] != message or len(asm) != len(numbers) or len(rust) != len(numbers):
        raise ValueError("Разные входные данные или число вариантов")
    for n, a, r in zip(numbers, asm, rust, strict=True):
        if (
            r["message"] != message
            or int(r["number"]) != n
            or int(r["k"]) != len(message)
        ):
            raise ValueError(f"Ошибка входа в варианте {n}")
        if r["syndrome"] != "0" or int(r["damaged"], 16) == 0:
            raise ValueError(f"Ошибка проверки кадра в варианте {n}")
        for key in ("number", "k", "w", "frame_len", "crc", "syndrome", "damaged"):
            if a[key] != r[key]:
                raise ValueError(f"Вариант {n}, {key}, ASM {a[key]}, Rust {r[key]}")
        r["asm_crc"] = a["crc"]
    return rust


def experiment():
    rows = compare()
    extra = compare(alternative=True)[0]
    if len(rows[0]["message"]) != 1000 or extra["message"] != rows[0]["message"]:
        raise ValueError("Требуется единый вход K = 1000")
    return rows, extra


def main():
    rows, _ = experiment()
    random_asm = run(ASM)[0]
    if len(random_asm) != 1000 or set(random_asm) - set("01"):
        raise ValueError("Генератор ASM вернул некорректную строку")
    for bits in ("0", "1", "00001", "1101011011", "1" * 64, random_asm):
        compare(bits)
        compare(bits, alternative=True)
    for row in rows:
        number = row["number"]
        single = run(ASM, number, row["message"], "1000")
        if len(single) != 3 or single[2].split("\t")[4] != row["crc"]:
            raise ValueError(f"Ошибка выбора варианта {number}")
    for args in (
        ["0"],
        ["31"],
        ["-1"],
        ["all", ""],
        ["1", "2"],
        ["12", "001", "4"],
        ["5", "101", "3x"],
        ["12", "1", "1", "extra"],
    ):
        run(ASM, *args, valid=False)
    print("Rust и ARM64 совпали для 30 вариантов и дополнительного опыта № 27.")
    print("Проверены 7 входов, выбор каждого варианта и 8 ошибок ввода ASM.")


if __name__ == "__main__":
    main()
