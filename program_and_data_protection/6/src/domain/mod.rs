//! Полиномиальное деление над GF(2). Порядок битов — от старшего к младшему.
mod variants;
pub use variants::{CRC30_ALTERNATIVE, VARIANTS, Variant};

use thiserror::Error;

#[derive(Debug, Error, PartialEq, Eq)]
pub enum BitError {
    #[error("последовательность пуста")]
    Empty,
    #[error("задано K = {expected}, получено {actual} бит")]
    Length { expected: usize, actual: usize },
    #[error("в позиции {position} ожидается 0 или 1, получено {value}")]
    Invalid { position: usize, value: u8 },
}

fn validate(bits: &[u8], k: usize) -> Result<(), BitError> {
    if bits.len() != k {
        return Err(BitError::Length {
            expected: k,
            actual: bits.len(),
        });
    }
    if bits.is_empty() {
        return Err(BitError::Empty);
    }
    if let Some((i, &value)) = bits.iter().enumerate().find(|&(_, &b)| b > 1) {
        return Err(BitError::Invalid {
            position: i + 1,
            value,
        });
    }
    Ok(())
}

/// Полный делитель, включая x^W. При W = 64 для него нужен 65-й бит.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Generator(u128);

impl Generator {
    /// Степени берутся из таблицы в строго убывающем порядке, включая 0.
    const fn from_powers(powers: &[u8]) -> Self {
        let mut previous = 65;
        let mut value = 0;
        let mut i = 0;
        while i < powers.len() {
            let power = powers[i];
            assert!(power < previous);
            value |= 1u128 << power;
            previous = power;
            i += 1;
        }
        assert!(previous == 0 && value > 1);
        Self(value)
    }

    pub fn width(self) -> usize {
        self.0.ilog2() as usize
    }

    pub fn divisor(self) -> u128 {
        self.0
    }

    /// Отправитель дописывает W нулей. Каждый элемент среза — один бит.
    pub fn checksum(self, bits: &[u8], k: usize) -> Result<u64, BitError> {
        validate(bits, k)?;
        let zeros = std::iter::repeat_n(0, self.width());
        Ok(self.divide(bits.iter().copied().chain(zeros)))
    }

    /// Храним W бит, включая ведущие нули.
    pub fn encode(self, bits: &[u8], k: usize) -> Result<Frame, BitError> {
        let crc = self.checksum(bits, k)?;
        let mut frame = bits.to_vec();
        frame.extend((0..self.width()).rev().map(|i| ((crc >> i) & 1) as u8));
        Ok(Frame { bits: frame, crc })
    }

    /// Делим кадр без дополнения.
    pub fn syndrome(self, frame: &[u8]) -> Result<u64, BitError> {
        validate(frame, frame.len())?;
        Ok(self.divide(frame.iter().copied()))
    }

    fn divide(self, bits: impl Iterator<Item = u8>) -> u64 {
        let top = 1u128 << self.width();
        let mut register = 0u128;
        for bit in bits {
            register = (register << 1) | u128::from(bit);
            if register & top != 0 {
                register ^= self.0;
            }
        }
        // Степень остатка ниже W, хватает u64.
        register as u64
    }
}

#[derive(Debug)]
pub struct Frame {
    bits: Vec<u8>,
    crc: u64,
}

impl Frame {
    pub fn bits(&self) -> &[u8] {
        &self.bits
    }

    pub fn crc(&self) -> u64 {
        self.crc
    }
}
