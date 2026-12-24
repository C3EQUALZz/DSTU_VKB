"""Иллюстрации для приложений из тех же файлов, что участвуют в сборке."""

import struct
import subprocess
from pathlib import Path
from textwrap import dedent

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "target" / "snippets"
FONT = "/System/Library/Fonts/Supplemental/Courier New.ttf"

# Ищем начало и конец по коду, чтобы номера строк не устаревали.
PARTS = [
    (
        "А.1",
        "Генерация битов",
        "src/infrastructure/mod.rs",
        "impl BitSource for RandomBits",
        "#[derive(Clone)]",
    ),
    (
        "А.2",
        "Расчёт CRC и сборка кадра",
        "src/domain/mod.rs",
        "    pub fn checksum(",
        "    /// Делим кадр",
    ),
    (
        "А.3",
        "Синдром и деление над полем GF(2)",
        "src/domain/mod.rs",
        "    pub fn syndrome(",
        "\n}\n",
    ),
    (
        "А.4",
        "Регистрация зависимостей в контейнере",
        "src/main.rs",
        "fn container<",
        "fn run(",
    ),
    (
        "А.5",
        "Проверка кадра до и после инверсии бита",
        "src/application.rs",
        "fn measure(",
        None,
    ),
    ("Б.1", "Генерация 1000 бит", "asm/main.s", "Lrandom:", "Lstart:"),
    (
        "Б.2",
        "Деление в регистре ARM64",
        "asm/crc.s",
        "_crc_remainder:",
        "// x0 — адрес конца",
    ),
    (
        "Б.3",
        "Запись контрольных битов в конец кадра",
        "asm/crc.s",
        "_append_crc:",
        None,
    ),
    (
        "Б.4",
        "Выбор полинома и проверка двух кадров",
        "asm/main.s",
        "Lvariant:",
        "    cmp     x21, #31",
    ),
]


def render():
    OUT.mkdir(parents=True, exist_ok=True)
    pictures = {}
    for number, name, file, start, stop in PARTS:
        source = (ROOT / file).read_text()
        rust = file.endswith(".rs")
        if rust:
            source = subprocess.run(
                [
                    "rustfmt",
                    "--edition",
                    "2024",
                    "--config",
                    "max_width=60,skip_children=true",
                ],
                input=source,
                text=True,
                capture_output=True,
                check=True,
            ).stdout
        first = source.index(start)
        end = source.index(stop, first) if stop else len(source)
        code = dedent(source[first:end]).strip()
        length = max(map(len, code.splitlines()))
        if length > 63:
            raise ValueError(f"{number} слишком длинная строка ({length})")
        path = OUT / (number + Path(file).suffix)
        path.write_text(code)
        image = path.with_suffix(path.suffix + ".png")
        subprocess.run(
            [
                "freeze",
                str(path),
                "-l",
                "rust" if rust else "gas",
                "-t",
                "github",
                "--font.file",
                FONT,
                "--font.family",
                "Courier New",
                "--font.size",
                "36",
                "--line-height",
                "1.14",
                "-W",
                "1440",
                "-p",
                "21",
                "-m",
                "0",
                "--border.width",
                "2",
                "--border.color",
                "#bacbdb",
                "-o",
                str(image),
            ],
            check=True,
            capture_output=True,
        )
        width, height = struct.unpack(">II", image.read_bytes()[16:24])
        print(number, len(code.splitlines()), length, width, height / 3)
        pictures[number] = (name, file, code, image)
    return pictures


if __name__ == "__main__":
    render()
