"""Создание 30 отчётов DOCX из результатов двух собранных программ."""

from functools import partial
from pathlib import Path
from textwrap import wrap
from zipfile import ZipFile

from check import ROOT, SEED, experiment
from docx import Document
from docx.enum.table import WD_CELL_VERTICAL_ALIGNMENT, WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH as Align
from docx.enum.text import WD_TAB_ALIGNMENT, WD_TAB_LEADER
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Mm, Pt
from snippets import PARTS, render

OUT = ROOT / "Отчеты"
TEMPLATE = Path(__file__).parent / "templates" / "dstu.docx"
AUTHOR = "Ковалев Данил Петрович"
TEACHER = "Скляров Алексей Викторович"
GROUP = "ВКБ53"
TOPIC = "Исследование циклического избыточного кода (CRC)"
CONTENTS = {
    3: "1 Цель работы и задание",
    4: "2 Полиномиальное деление",
    5: "3 Реализация на Rust",
    6: "4 Реализация на ассемблере ARM64",
    7: "5 Порядок запуска и входные данные",
    8: "6 Результаты эксперимента",
    9: "7 Ответы на контрольные вопросы",
    10: "Заключение",
    11: "Перечень использованных информационных ресурсов",
    12: "Приложение А Листинги программы на Rust",
    15: "Приложение Б Листинги программы на ассемблере ARM64",
}


def polynomial(value):
    powers = [i for i in reversed(range(value.bit_length())) if value & (1 << i)]
    superscript = str.maketrans("0123456789", "⁰¹²³⁴⁵⁶⁷⁸⁹")
    return " + ".join(
        "1" if p == 0 else "x" if p == 1 else "x" + str(p).translate(superscript)
        for p in powers
    )


def hx(bits):
    return f"0x{int(bits, 2):0{(len(bits) + 3) // 4}X}"


def init_doc(n, name):
    """Титул и основной текст разделены разрывом раздела в шаблоне ДГТУ."""
    doc = Document(TEMPLATE)
    meta = doc.core_properties
    meta.title = f"Лабораторная работа № 6. Вариант № {n}. {TOPIC}"
    meta.author = AUTHOR
    meta.last_modified_by = AUTHOR
    meta.keywords = f"ДГТУ, {GROUP}, лабораторная работа № 6, {name}"
    fields = {
        "topic": TOPIC,
        "number": n,
        "name": name,
        "group": GROUP,
        "author": AUTHOR,
        "teacher": TEACHER,
    }
    for p in doc.paragraphs:
        for run in p.runs:
            if "{" in run.text:
                run.text = run.text.format(**fields)
    return doc


def line(
    doc,
    text,
    *,
    size=14,
    bold=False,
    align=Align.LEFT,
    before=0,
    after=0,
    new=False,
    single=False,
    style="Текст отчёта",
):
    p = doc.add_paragraph(style=style)
    pf = p.paragraph_format
    pf.first_line_indent = Mm(0)
    pf.page_break_before = new
    pf.space_before, pf.space_after = Pt(before), Pt(after)
    pf.line_spacing = 1 if single else 1.15
    p.alignment = align
    r = p.add_run(text)
    r.bold, r.font.size = bold, Pt(size)
    return p


def paragraph(doc, text):
    p = doc.add_paragraph(style="Текст отчёта")
    p.paragraph_format.line_spacing = 1.15
    for i, part in enumerate(text.split("`")):
        p.add_run(part).italic = i % 2 == 1
    return p


def heading(doc, title, centered=False, new=True):
    p = line(
        doc,
        title,
        size=16,
        bold=True,
        align=Align.CENTER if centered else Align.LEFT,
        after=28,
        new=new,
        style="Раздел отчёта" if centered else "Этап работы",
    )
    if not centered:
        p.paragraph_format.first_line_indent = Mm(12.5)
    p.paragraph_format.keep_with_next = True
    return p


def mono(doc, text):
    p = line(doc, text, size=12, single=True, before=6, after=6, style="Текст листинга")
    p.runs[0].font.name = "Courier New"
    return p


def table(doc, title, rows, widths):
    caption = line(doc, title, size=12, before=7, after=5, style="Название таблицы")
    caption.paragraph_format.keep_with_next = True
    word, rest = title.split(" ", 1)
    caption.runs[0].text = word
    spacing = OxmlElement("w:spacing")
    spacing.set(qn("w:val"), "26")
    caption.runs[0]._r.get_or_add_rPr().append(spacing)
    caption.add_run(" " + rest)
    table = doc.add_table(rows=0, cols=len(widths))
    table.autofit = False
    table.style = "Table Grid"
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    for column, width in zip(table.columns, widths):
        column.width = Mm(width)
    for i, data in enumerate(rows):
        row = table.add_row()
        properties = row._tr.get_or_add_trPr()
        properties.append(OxmlElement("w:cantSplit"))
        if i == 0:
            properties.append(OxmlElement("w:tblHeader"))
        cells = row.cells
        for j, (cell, text, width) in enumerate(zip(cells, data, widths, strict=True)):
            cell.width = Mm(width)
            cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
            p = cell.paragraphs[0]
            p.style = "Данные таблицы"
            p.alignment = Align.LEFT if j == 0 and i else Align.CENTER
            f = p.paragraph_format
            f.space_before = f.space_after = Pt(3)
            f.line_spacing = 1
            f.first_line_indent = Mm(0)
            r = p.add_run(str(text))
            r.font.size = Pt(12)
            r.bold = not i
            if not i:
                borders = OxmlElement("w:tcBorders")
                bottom = OxmlElement("w:bottom")
                bottom.set(qn("w:val"), "double")
                bottom.set(qn("w:sz"), "4")
                borders.append(bottom)
                cell._tc.get_or_add_tcPr().append(borders)


def contents(doc):
    # Шаблон уже начинает второй раздел с нового листа.
    heading(doc, "Содержание", True, new=False)
    for page, title in CONTENTS.items():
        p = line(doc, f"{title}\t{page}", after=9)
        p.paragraph_format.tab_stops.add_tab_stop(
            Mm(175), WD_TAB_ALIGNMENT.RIGHT, WD_TAB_LEADER.DOTS
        )


def task(doc, row):
    n, w, name = row["number"], int(row["w"]), row["name"]
    divisor = int(row["divisor"], 16)
    low = divisor ^ (1 << w)
    heading(doc, CONTENTS[3])
    p = partial(paragraph, doc)
    p(
        "Цель работы — научиться вычислять циклический избыточный код побитовым делением и проверять, сохранилось ли сообщение при передаче. Одна реализация написана на Rust, вторая — на языке ассемблера для процессора ARM64."
    )
    p(
        f"По таблице вариантов [1, с. 6–8] для варианта № {n} задан {name}. Его образующий полином имеет вид"
    )
    line(
        doc,
        "G(x) = " + polynomial(divisor) + ".",
        align=Align.CENTER,
        before=9,
        after=9,
    )
    p(
        f"Старшая степень W равна {w}. Для записи полного делителя нужны {w + 1} разрядов. В шестнадцатеричной записи он равен {row['divisor']}. Если убрать старшую единицу, останется маска 0x{low:X}. Обе записи задают один полином."
    )
    if n == "27":
        p(
            "В строке 27 название указывает на 30 бит, а формула начинается с x³². В основном опыте используется напечатанная формула. Для сравнения выполнен второй расчёт с заменой только x³² на x³⁰."
        )
    p(
        "Задание состоит из трёх действий. Сначала требуется реализовать функцию, которая принимает последовательность двоичных цифр и её длину K. Затем нужно сгенерировать случайную последовательность при K = 1000. Наконец, следует добавить полученный CRC справа и разделить весь кадр на тот же полином."
    )
    p(
        f"Для выбранного варианта длина передаваемого кадра составит 1000 + {w} = {1000 + w} бит. Ожидается нулевой остаток. Дополнительно программа меняет первый бит кадра и проверяет, что остаток становится ненулевым."
    )
    p(
        "Используется порядок битов из методички. Регистр изначально нулевой, отражения битов и заключительного сложения с маской нет. Название варианта служит обозначением строки таблицы. Параметры одноимённых сетевых протоколов отдельно не применяются."
    )


def arithmetic(doc, row):
    heading(doc, CONTENTS[4])
    p = partial(paragraph, doc)
    p(
        "Биты сообщения задают коэффициенты полинома M(x). Например, запись 1011 соответствует x³ + x + 1. В поле GF(2) единица при сложении с единицей даёт ноль. Поэтому вычитание делителя выполняется операцией XOR без займа между разрядами."
    )
    p(
        "Справа к сообщению дописывают W нулей. Это умножение на x в степени W. Остаток R(x) от деления дополненного сообщения на G(x) занимает не более W бит. Запись R(x) вместе с ведущими нулями заменяет дописанные нули."
    )
    p(
        "Проверим расчёт на примере из методички [1, с. 4–5]. Для сообщения 1101011011 и делителя 10011 степень равна четырём. В таблице 1 каждый раз старшую единицу делителя совмещаем со старшей единицей текущего остатка."
    )
    a = int("11010110110000", 2)
    steps = [("Шаг", "До XOR", "Сдвинутый делитель", "После XOR")]
    while a >= 16:
        b = 19 << (a.bit_length() - 5)
        steps.append((len(steps), f"{a:014b}", f"{b:014b}", f"{a ^ b:014b}"))
        a ^= b
    table(
        doc,
        "Таблица 1 – Деление в столбик для контрольного примера",
        steps,
        [17, 47, 57, 47],
    )
    p(
        "В результате остаётся 1110. Подставляем его вместо четырёх нулей и получаем 11010110111110. При делении этого кадра остаток равен 0000. В общем случае к кратному G(x) дважды прибавляется один и тот же R(x), а их сумма по модулю два равна нулю."
    )
    w = int(row["w"])
    p(
        f"Для варианта № {row['number']} есть простая ручная проверка. Если подать один бит 1, после дополнения получится x в степени {w}. Единственный XOR с {row['divisor']} оставит 0x{int(row['divisor'], 16) ^ (1 << w):X}. Это младшие {w} разрядов делителя."
    )


def rust(doc, row):
    heading(doc, CONTENTS[5])
    p = partial(paragraph, doc)
    p(
        "В программе выделены предметная область, сценарий эксперимента и внешние средства ввода. Код основных операций приведён в приложении А. Листинг А.1 показывает, как из начального значения создаётся генератор `ChaCha8Rng`. На каждой итерации он возвращает логическое значение, которое преобразуется в один числовой бит."
    )
    p(
        "Модуль `domain` хранит образующий полином в типе `Generator`. При сборке компилятор проверяет, что степени строго убывают, не превышают 64 и заканчиваются нулём. В результате свободный член всегда равен единице. Тип `Frame` хранит кадр и соответствующий ему остаток."
    )
    p(
        f"Листинг А.2 показывает работу отправителя. Функция `checksum` сверяет K с длиной среза и проверяет каждый бит. Итератор `chain` передаёт в деление ещё {row['w']} нулевых битов без создания копии сообщения. Метод `encode` переносит биты CRC в конец кадра от старшего к младшему."
    )
    p(
        "Листинг А.3 показывает общий цикл деления. В регистре `u128` даже при W = 64 помещается временный 65-й разряд. Если после сдвига этот разряд установлен, XOR с полным делителем его обнуляет. Для проверки метод `syndrome` передаёт в цикл уже готовый кадр без дополнительных нулей."
    )
    p(
        "Модуль `application` определяет интерфейс `BitSource`. В модуле `infrastructure` его реализуют генератор и источник битов из командной строки. Листинг А.4 показывает регистрацию источника и сценария в `froodi`. Контейнер создаёт объекты на время одного запуска. В тесте источник можно передать прямо в конструктор."
    )
    p(
        "Листинг А.5 показывает проверку двух кадров. В случае ошибки сценарий возвращает номер варианта и оба синдрома. События `tracing` уходят в поток диагностики, поэтому таблицу результатов можно записать в файл отдельно."
    )


def asm(doc, row):
    heading(doc, CONTENTS[6])
    p = partial(paragraph, doc)
    w = int(row["w"])
    p(
        "Версия для macOS на Apple Silicon собирается встроенным ассемблером Apple Clang. В исполняемый файл входят два исходных модуля. В `main.s` находятся проверка аргументов, генерация, таблица вариантов и вывод. В `crc.s` реализованы деление и запись остатка. Вызовов к программе на Rust нет."
    )
    p(
        "В приложении Б приведены фрагменты программы. Листинг Б.1 показывает подготовку 1000 символов. Системная функция `arc4random_buf` заполняет память случайными байтами. Команда `and` сохраняет младший бит, а прибавление кода символа «0» превращает его в «0» или «1». В конце буфера зарезервировано ещё 65 байт для CRC и признака конца строки."
    )
    p(
        f"Листинг Б.2 показывает подпрограмму `_crc_remainder`. Регистр `x0` указывает на данные, `x1` содержит их длину, `x2` задаёт W = {w}, а `x3` хранит маску 0x{int(row['divisor'], 16) ^ (1 << w):X}. Текущий остаток находится в `x4`. Перед сдвигом команда `lsr` копирует бит с индексом {w - 1} в `x8`."
    )
    p(
        "Команда `orr` совмещает сдвиг регистра и ввод очередного бита. Затем маска в `x6` оставляет младшие W разрядов. Если вытесненный бит равен единице, команда `eor` складывает остаток с младшими коэффициентами делителя. Старший разряд уже отброшен, поэтому этот приём работает и при W = 64."
    )
    p(
        "Листинг Б.3 показывает запись остатка с конца буфера. Сначала выделяется младший бит CRC, затем позиция сдвигается влево. В готовой строке старший разряд оказывается первым. Листинг Б.4 объединяет эти операции. После замены нулей на CRC программа проверяет кадр, инвертирует первый бит, повторяет деление и восстанавливает исходное сообщение."
    )


def execution(doc, row):
    heading(doc, CONTENTS[7])
    n = row["number"]
    p = partial(paragraph, doc)
    p(
        "Команды выполняются в каталоге лабораторной работы на macOS. Для первой программы нужны Rust и Cargo. Вторую собирает Apple Clang. Сначала выполняются сборка и опыт на фиксированном входе."
    )
    mono(
        doc,
        f"""cargo build --locked
clang -arch arm64 asm/main.s asm/crc.s -o target/crc-asm
target/debug/crc-lab -v {n} --seed {SEED} --tsv > target/run.tsv
bits=$(tail -n 1 target/run.tsv | cut -f 10)
target/crc-asm {n} "$bits" 1000""",
    )
    p(
        f"Параметр `--seed {SEED}` задаёт начальное значение генератора. Десятое поле строки результата содержит все биты. Передача этого поля второй программе позволяет сравнивать результаты на одном входе. Ниже записаны 20 строк по 50 бит. Переносы при вводе не учитываются."
    )
    mono(doc, "\n".join(wrap(row["message"], 50)))
    p(
        "Для нового случайного опыта достаточно убрать параметр начального значения или запустить программу на ассемблере только с номером варианта. Для собственного ввода на Rust служат параметры `--bits` и `-k`. Длина должна совпасть с числом двоичных цифр."
    )


def results(doc, row, extra):
    heading(doc, CONTENTS[8])
    n, w, bits = row["number"], int(row["w"]), row["crc"]
    p = partial(paragraph, doc)
    p(
        f"Для варианта № {n} получен остаток {hx(bits)}. При записи в кадр он занимает ровно {w} бит. В таблице 2 сопоставлены результаты двух исполняемых файлов. Значения CRC и синдромов приведены в шестнадцатеричной записи."
    )
    table(
        doc,
        "Таблица 2 – Проверка передачи сообщения",
        [
            ("Показатель", "Rust", "ARM64"),
            ("Длина сообщения, бит", 1000, 1000),
            ("Ширина CRC, бит", w, w),
            ("Контрольная сумма", hx(bits), hx(row["asm_crc"])),
            ("Длина кадра, бит", row["frame_len"], row["frame_len"]),
            ("Синдром кадра", 0, 0),
            ("Синдром после инверсии", row["damaged"], row["damaged"]),
        ],
        [65, 52, 52],
    )
    p(
        "Двоичная запись контрольной суммы приведена ниже. Чтобы восстановить кадр, достаточно приписать её справа к последовательности из раздела 5."
    )
    mono(doc, bits)
    p(
        f"Последние 16 бит исходного сообщения равны {row['message'][-16:]}. Приёмник делит все {row['frame_len']} бит и получает ноль. После замены первого бита с {row['message'][0]} на {1 - int(row['message'][0])} остаток равен {row['damaged']}. Таким образом, один и тот же делитель принимает исходный кадр и обнаруживает внесённое искажение."
    )
    if n == "27":
        p(
            f"Дополнительный опыт с делителем {extra['divisor']} и W = 30 запускается ключом `--degree-30` в Rust и аргументом `27-30` в ARM64. Обе программы получили CRC {hx(extra['crc'])}, длину 1030 бит, нулевой синдром целого кадра и {extra['damaged']} после инверсии."
        )
    else:
        p(
            "Нулевого синдрома недостаточно для проверки самой реализации. Отправитель и приёмник могли бы одинаково ошибаться. Поэтому отдельный тест делит массив коэффициентов в столбик и сопоставляет каждый бит остатка с результатом регистра."
        )
    p(
        "При автоматической проверке использовались также короткие строки, ведущие нули и вход из 64 единиц. На ошибочной строке или при несовпадении K обе программы завершались с кодом ошибки."
    )


def questions(doc):
    heading(doc, CONTENTS[9])
    items = [
        (
            "1 Как расшифровывается и переводится CRC?",
            "Cyclic Redundancy Check означает «циклическая проверка избыточности». Термин Cyclic Redundancy Code переводится как «циклический избыточный код». Первый термин обозначает процедуру проверки, второй — применяемый код.",
        ),
        (
            "2 Для каких целей обычно используют CRC?",
            "CRC помогает обнаруживать случайные изменения данных при передаче и хранении. Например, получатель проверяет кадр до обработки полезной нагрузки. При ошибке он может запросить повторную передачу.",
        ),
        (
            "3 Что такое CRC?",
            "В рассматриваемой схеме это W контрольных битов. Они представляют остаток от деления полинома сообщения, умноженного на x в степени W, на образующий полином степени W. Для фиксированного W возможны только 2 в степени W разных значений, поэтому у разных сообщений могут совпасть CRC.",
        ),
        (
            "4 Чем отличается CRC-арифметика?",
            "Каждый коэффициент принимает одно из двух значений. Сложение и вычитание выполняются независимо в каждом разряде по модулю 2. Например, 1011 XOR 0110 даёт 1101. При делении сдвинутая копия делителя обнуляет очередную старшую единицу.",
        ),
        (
            "5 Как устроен простейший алгоритм вычисления CRC?",
            "Регистр обнуляют, к сообщению справа добавляют W нулей. Для каждого бита запоминают старший разряд регистра, сдвигают регистр влево и вводят новый бит справа. Если вытеснена единица, выполняют XOR с младшими W коэффициентами делителя. Полученный остаток записывают после сообщения. Приёмник делит кадр без дополнения и проверяет, равен ли остаток нулю.",
        ),
    ]
    for question, answer in items:
        line(doc, question, bold=True, before=10, after=4)
        paragraph(doc, answer)


def conclusion(doc, row):
    heading(doc, CONTENTS[10], True)
    p = partial(paragraph, doc)
    w = int(row["w"])
    p(
        f"В ходе лабораторной работы исследован полином варианта № {row['number']} ({row['name']}). Входное сообщение из 1000 бит после добавления CRC заняло {row['frame_len']} бит. Объём передаваемых данных вырос на {str(w / 10).replace('.', ',')} % относительно исходного сообщения."
    )
    p(
        f"При одинаковом входе реализации на Rust и ARM64 вычислили контрольную сумму {hx(row['crc'])}. После присоединения {w} контрольных битов деление полного кадра дало нулевой остаток. При изменении первого разряда получен синдром {row['damaged']}. В этом опыте ошибка обнаружена."
    )
    p(
        "Сравнение реализаций показывает, как обойти ограничение разрядности регистра. В Rust можно временно сохранить старший разряд делителя вместе с остатком. На ARM64 достаточно запомнить бит до сдвига и использовать сокращённую маску. Обе схемы выполняют одно и то же деление."
    )
    p(
        "Одиночное искажение меняет полином кадра на одну степень x. Делитель с ненулевым свободным членом и положительной степенью не может делить такой одночлен без остатка. Это объясняет результат опыта. Для нескольких изменённых битов нулевой остаток возможен, поэтому он означает лишь отсутствие обнаруженной ошибки."
    )
    p(
        "Если изменить порядок поступления битов, не учесть ведущие нули остатка или выбрать другую степень полинома, может измениться передаваемый кадр. Для повторения эксперимента существенны одновременно исходные биты, их число, полином и правила обработки регистра."
    )


def sources(doc):
    heading(doc, CONTENTS[11], True)
    paragraph(
        doc,
        "1 Лабораторная работа № 6. Исследование циклического избыточного кода (CRC). Дисциплина «Защита программ и данных». Методические указания. 8 с.",
    )
    paragraph(
        doc,
        "2 Донской государственный технический университет. Правила оформления письменных работ обучающихся для технических направлений подготовки. Редакция 6. Приказ ДГТУ № 282 от 18.12.2025. Разделы 5 и 9.",
    )
    line(
        doc,
        "https://tpi.donstu.ru/sveden/files/eis/282_Pravila_texnich._napravlenii..pdf",
        size=12,
        after=16,
    )
    paragraph(
        doc,
        "3 Исходные тексты лабораторной работы № 6. Модули программы на Rust, файлы `asm/main.s` и `asm/crc.s`, тесты `tests/crc.rs` и `tests/cli.rs`. Электронное приложение к отчёту.",
    )
    paragraph(
        doc,
        "Для воспроизведения результатов в комплект входят описание команд в README.md и сценарий `scripts/check.py`. Для проверки требуются собранные исполняемые файлы обеих программ. Иллюстрации листингов подготовлены из этих же исходных текстов утилитой `freeze`.",
    )


def appendices(doc, images):
    for num, (title, file, code, image) in images.items():
        if num in ("А.1", "Б.1"):
            language = "Rust" if num == "А.1" else "ассемблере ARM64"
            h = heading(doc, f"Приложение {num[0]}", True)
            h.paragraph_format.space_after = Pt(5)
            line(
                doc,
                f"Листинги программы на {language}",
                align=Align.CENTER,
                bold=True,
                single=True,
                after=7,
                style="Название приложения",
            )
        caption = line(
            doc,
            f"Листинг {num} – {title}",
            before=5,
            after=3,
            new=num in ("А.3", "А.5", "Б.3"),
            style="Название листинга",
            single=True,
        )
        caption.paragraph_format.keep_with_next = True
        p = line(doc, "", single=True, align=Align.CENTER, style="Иллюстрация отчёта")
        p.paragraph_format.keep_with_next = False
        shape = p.add_run().add_picture(str(image), width=Pt(480))
        shape._inline.docPr.set("descr", f"{file}\n{code}")
        shape._inline.docPr.set("title", f"Листинг {num} – {title}")


def validate(path, row):
    with ZipFile(path) as archive:
        if archive.testzip() is not None:
            raise ValueError(f"Повреждён документ {path}")
    doc = Document(path)
    text = "\n".join(p.text for p in doc.paragraphs)
    expected = [
        f"Вариант № {row['number']} ",
        polynomial(int(row["divisor"], 16)),
        row["crc"],
        row["damaged"],
        "\n".join(wrap(row["message"], 50)),
    ]
    if any(fragment not in text for fragment in expected):
        raise ValueError(f"Нет данных варианта в {path}")
    # Кроме снимков кода на титульном листе находится эмблема университета.
    if len(doc.inline_shapes) != len(PARTS) + 1 or len(doc.tables) != 2:
        raise ValueError(f"Не все иллюстрации и таблицы сохранены в {path}")
    for num, *_ in PARTS:
        if text.count("Листинг " + num) != 2:
            raise ValueError(f"Не найдена ссылка на листинг {num}")
    if len(doc.sections) != 2:
        raise ValueError(f"Отсутствует раздел основной части в {path}")
    title, main = doc.sections
    city = title.first_page_footer._element.xpath(".//w:t/text()")
    stamp = main.footer._element
    if not title.different_first_page_header_footer or "Ростов-на-Дону" not in city:
        raise ValueError(f"Неверный колонтитул титульного листа в {path}")
    if not stamp.xpath(".//wp:anchor") or not stamp.xpath(
        ".//w:instrText[contains(., 'PAGE')]"
    ):
        raise ValueError(f"Отсутствует рамка или поле номера листа в {path}")
    if not {"ЛР № 6", "Лист", "Подпись", "Дата"} <= set(stamp.xpath(".//w:t/text()")):
        raise ValueError(f"Неполная основная надпись в {path}")
    if sum(bool(p.paragraph_format.page_break_before) for p in doc.paragraphs) != 14:
        raise ValueError("Нарушена структура страниц")


def main():
    rows, extra = experiment()
    images = render()
    OUT.mkdir(exist_ok=True)
    for row in rows:
        number = row["number"]
        doc = init_doc(number, row["name"])
        contents(doc)
        task(doc, row)
        arithmetic(doc, row)
        rust(doc, row)
        asm(doc, row)
        execution(doc, row)
        results(doc, row, extra)
        questions(doc)
        conclusion(doc, row)
        sources(doc)
        appendices(doc, images)
        path = OUT / f"CRC-{int(number):02}.docx"
        doc.save(path)
        validate(path, row)
    print(f"Создано и проверено документов Word: {len(rows)}")


if __name__ == "__main__":
    main()
