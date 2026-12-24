//! Источники данных для обычного запуска и повторяемых экспериментов.
use crate::application::BitSource;
use rand::{Rng, SeedableRng};
use rand_chacha::ChaCha8Rng;

#[derive(Clone)]
pub struct RandomBits(pub u64);

impl BitSource for RandomBits {
    fn read(&self, k: usize) -> Vec<u8> {
        let mut rng = ChaCha8Rng::seed_from_u64(self.0);
        (0..k).map(|_| u8::from(rng.random::<bool>())).collect()
    }
}

#[derive(Clone)]
pub struct SuppliedBits(pub Vec<u8>);

impl BitSource for SuppliedBits {
    fn read(&self, _k: usize) -> Vec<u8> {
        // Сохраняем исходную длину, чтобы домен мог выявить ошибку в K.
        self.0.clone()
    }
}
