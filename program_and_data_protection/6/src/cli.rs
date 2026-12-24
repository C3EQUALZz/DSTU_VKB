use clap::Parser;
use crc_lab::{
    application::{Batch, LAB_LENGTH},
    domain::{CRC30_ALTERNATIVE, VARIANTS, Variant},
    infrastructure::{RandomBits, SuppliedBits},
};
use std::io::{self, Write};
use tracing::info;

pub enum Input {
    Random(RandomBits),
    Supplied(SuppliedBits),
}

#[derive(Parser)]
#[command(version, about = "ЛР № 6. Расчёт и проверка CRC для всех 30 вариантов")]
pub struct Args {
    /// Номер от 1 до 30. Без параметра выполняются все варианты
    #[arg(short, long, value_parser = clap::value_parser!(u8).range(1..=30))]
    variant: Option<u8>,
    /// Собственное сообщение в виде строки из нулей и единиц
    #[arg(short, long, conflicts_with = "seed", value_parser = parse_bits)]
    bits: Option<VecBits>,
    /// Длина K. По умолчанию 1000 для генератора или длина строки
    #[arg(short = 'k', long, value_parser = clap::value_parser!(u32).range(1..=10_000_000))]
    length: Option<u32>,
    /// Начальное значение генератора для повторения опыта
    #[arg(long)]
    seed: Option<u64>,
    /// Дополнительный расчёт № 27 при замене x^32 на x^30
    #[arg(long, conflicts_with = "variant")]
    degree_30: bool,
    /// Вывести результаты и входные биты в формате TSV
    #[arg(long)]
    pub tsv: bool,
}

#[derive(Clone)]
struct VecBits(Vec<u8>);

fn parse_bits(value: &str) -> Result<VecBits, String> {
    if value.is_empty() {
        return Err("нужен хотя бы один бит".into());
    }
    let mut bits = Vec::with_capacity(value.len());
    for (i, ch) in value.chars().enumerate() {
        match ch {
            '0' => bits.push(0),
            '1' => bits.push(1),
            _ => {
                return Err(format!(
                    "символ {ch:?} в позиции {}, ожидается 0 или 1",
                    i + 1
                ));
            }
        }
    }
    Ok(VecBits(bits))
}

impl Args {
    pub fn variants(&self) -> &'static [Variant] {
        if self.degree_30 {
            return std::slice::from_ref(&CRC30_ALTERNATIVE);
        }
        match self.variant {
            Some(n) => &VARIANTS[usize::from(n - 1)..usize::from(n)],
            None => &VARIANTS,
        }
    }

    pub fn input(self) -> (Input, usize) {
        let k = self.length.map(|n| n as usize);
        match self.bits {
            Some(VecBits(bits)) => {
                let length = k.unwrap_or(bits.len());
                info!(length, "Ввод из командной строки");
                (Input::Supplied(SuppliedBits(bits)), length)
            }
            None => {
                let seed = self.seed.unwrap_or_else(rand::random);
                let length = k.unwrap_or(LAB_LENGTH);
                info!(seed, length, "Генерация последовательности ChaCha8");
                (Input::Random(RandomBits(seed)), length)
            }
        }
    }
}

pub fn print_results(batch: Batch, tsv: bool) -> io::Result<()> {
    let mut out = io::stdout().lock();
    let k = batch.message.len();
    let bits: String = batch.message.iter().map(|b| char::from(b'0' + b)).collect();
    if tsv {
        writeln!(
            out,
            "number\tname\tk\tw\tdivisor\tcrc\tframe_len\tsyndrome\tdamaged\tmessage"
        )?;
    } else {
        writeln!(out, "Сообщение (K = {k})")?;
        for chunk in bits.as_bytes().chunks(80) {
            out.write_all(chunk)?;
            writeln!(out)?;
        }
        writeln!(
            out,
            "\n№  Полином                W   Кадр  Остаток   Инверсия бита 1   CRC (двоичный)"
        )?;
    }
    for result in batch.results {
        let variant = result.variant;
        let (n, name) = (variant.number, variant.name);
        let w = variant.generator.width();
        let divisor = variant.generator.divisor();
        let crc = format!("{:0w$b}", result.crc);
        let len = k + w;
        let clean = result.syndrome;
        let damaged = result.damaged_syndrome;
        if tsv {
            writeln!(
                out,
                "{n}\t{name}\t{k}\t{w}\t{divisor:#X}\t{crc}\t{len}\t{clean}\t{damaged:#X}\t{bits}"
            )?;
        } else {
            writeln!(
                out,
                "{n:>2} {name:<21} {w:>2} {len:>6} {clean:>6} {damaged:>19X}   {crc}"
            )?;
        }
    }
    if !tsv {
        writeln!(
            out,
            "\nСиндромы указаны в HEX. Нулевой остаток у исходного кадра, ошибка после инверсии обнаружена."
        )?;
    }
    Ok(())
}
