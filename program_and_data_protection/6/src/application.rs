//! Сценарий опыта не зависит от консоли, алгоритма генератора и контейнера.
use crate::domain::{BitError, Variant};
use std::sync::Arc;
use thiserror::Error;
use tracing::info;

pub const LAB_LENGTH: usize = 1000;

/// Данные для одного опыта. Все варианты получают одно и то же сообщение.
pub trait BitSource: Send + Sync {
    fn read(&self, k: usize) -> Vec<u8>;
}

pub struct Experiment {
    source: Arc<dyn BitSource>,
}

pub struct Batch {
    pub message: Vec<u8>,
    pub results: Vec<Measurement>,
}

pub struct Measurement {
    pub variant: Variant,
    pub crc: u64,
    pub syndrome: u64,
    pub damaged_syndrome: u64,
}

#[derive(Debug, Error)]
pub enum ExperimentError {
    #[error(transparent)]
    Input(#[from] BitError),
    #[error(
        "вариант {number}, ошибочный результат проверки (кадр {clean}, после инверсии {damaged})"
    )]
    Verification {
        number: u8,
        clean: u64,
        damaged: u64,
    },
}

impl Experiment {
    pub fn new(source: Arc<dyn BitSource>) -> Self {
        Self { source }
    }

    pub fn run(&self, variants: &[Variant], k: usize) -> Result<Batch, ExperimentError> {
        let message = self.source.read(k);
        info!(
            bits = message.len(),
            variants = variants.len(),
            "Сообщение получено"
        );
        let mut results = Vec::with_capacity(variants.len());
        for &variant in variants {
            results.push(measure(variant, &message, k)?);
        }
        Ok(Batch { message, results })
    }
}

/// Сначала проверяем исходный кадр, затем инвертируем первый бит копии.
fn measure(variant: Variant, bits: &[u8], k: usize) -> Result<Measurement, ExperimentError> {
    let generator = variant.generator;
    let number = variant.number;
    let frame = generator.encode(bits, k)?;
    let crc = frame.crc();
    info!(
        number,
        crc,
        length = frame.bits().len(),
        "CRC добавлен к сообщению"
    );
    let syndrome = generator.syndrome(frame.bits())?;
    let mut damaged = frame.bits().to_vec();
    damaged[0] ^= 1;
    let damaged_syndrome = generator.syndrome(&damaged)?;
    info!(number, syndrome, damaged_syndrome, "Проверены оба кадра");
    if syndrome != 0 || damaged_syndrome == 0 {
        return Err(ExperimentError::Verification {
            number,
            clean: syndrome,
            damaged: damaged_syndrome,
        });
    }
    Ok(Measurement {
        variant,
        crc,
        syndrome,
        damaged_syndrome,
    })
}
