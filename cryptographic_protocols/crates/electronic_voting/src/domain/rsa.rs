use num_bigint::{BigUint, RandBigInt};
use num_integer::Integer;
use num_traits::One;
use rand::Rng;
use thiserror::Error;

const SMALL_PRIMES: [u32; 12] = [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37];
const ROUNDS: usize = 16;
const DEFAULT_EXPONENT: u32 = 65_537;

#[derive(Debug, Error)]
pub enum KeyError {
    #[error("Множители модуля RSA должны быть разными нечётными простыми числами.")]
    InvalidPrimes,
    #[error("Показатель e должен быть нечётным, больше 1, меньше φ(m) и взаимно простым с φ(m).")]
    InvalidExponent,
    #[error(
        "Открытый ключ должен содержать нечётный модуль m > 3 и нечётный показатель 1 < e < m."
    )]
    InvalidPublicKey,
}

#[derive(Clone, Debug)]
pub struct PublicKey {
    modulus: BigUint,
    exponent: BigUint,
}

impl PublicKey {
    pub fn new(modulus: BigUint, exponent: BigUint) -> Result<Self, KeyError> {
        if modulus <= BigUint::from(3u32)
            || modulus.is_even()
            || exponent <= BigUint::one()
            || exponent >= modulus
            || exponent.is_even()
        {
            return Err(KeyError::InvalidPublicKey);
        }
        Ok(Self { modulus, exponent })
    }

    pub fn modulus(&self) -> &BigUint {
        &self.modulus
    }

    pub fn exponent(&self) -> &BigUint {
        &self.exponent
    }

    pub fn apply(&self, value: &BigUint) -> BigUint {
        value.modpow(&self.exponent, &self.modulus)
    }

    pub fn challenge(&self, rng: &mut impl Rng) -> BigUint {
        rng.gen_biguint_range(&BigUint::from(2u32), &self.modulus)
    }

    pub fn accepts_answer(&self, challenge: &BigUint, answer: &BigUint) -> bool {
        answer < &self.modulus && self.apply(answer) == *challenge
    }
}

pub struct PrivateKey {
    public_key: PublicKey,
    exponent: BigUint,
}

impl PrivateKey {
    pub fn from_primes(
        p: &BigUint,
        q: &BigUint,
        e: BigUint,
        rng: &mut impl Rng,
    ) -> Result<Self, KeyError> {
        if p == q || p.is_even() || q.is_even() || !is_prime(p, rng) || !is_prime(q, rng) {
            return Err(KeyError::InvalidPrimes);
        }
        Self::from_distinct_primes(p, q, e)
    }

    fn from_distinct_primes(p: &BigUint, q: &BigUint, e: BigUint) -> Result<Self, KeyError> {
        let phi = (p - 1u32) * (q - 1u32);
        if e <= BigUint::one() || e >= phi || e.is_even() {
            return Err(KeyError::InvalidExponent);
        }
        let exponent = e.modinv(&phi).ok_or(KeyError::InvalidExponent)?;
        let public_key = PublicKey::new(p * q, e)?;
        Ok(Self {
            public_key,
            exponent,
        })
    }

    // Both factors have enough bits to keep e below φ(m).
    pub fn generate(factor_bits: u64, rng: &mut impl Rng) -> Self {
        let bits = factor_bits.max(16);
        let e = BigUint::from(DEFAULT_EXPONENT);
        loop {
            let p = generate_prime(bits, rng);
            let q = generate_prime(bits, rng);
            if p == q {
                continue;
            }
            if let Ok(key) = Self::from_distinct_primes(&p, &q, e.clone()) {
                return key;
            }
        }
    }

    pub fn public_key(&self) -> &PublicKey {
        &self.public_key
    }

    pub fn apply(&self, value: &BigUint) -> BigUint {
        value.modpow(&self.exponent, self.public_key.modulus())
    }
}

fn generate_prime(bits: u64, rng: &mut impl Rng) -> BigUint {
    loop {
        let mut candidate = rng.gen_biguint(bits);
        candidate.set_bit(bits - 1, true);
        candidate.set_bit(0, true);
        if is_prime(&candidate, rng) {
            return candidate;
        }
    }
}

pub fn is_prime(n: &BigUint, rng: &mut impl Rng) -> bool {
    let two = BigUint::from(2u32);
    if n < &two {
        return false;
    }
    for small in SMALL_PRIMES {
        if n == &BigUint::from(small) {
            return true;
        }
        if n % small == BigUint::ZERO {
            return false;
        }
    }

    let one = BigUint::one();
    let predecessor = n - &one;
    let mut odd_part = predecessor.clone();
    let mut twos = 0;
    while odd_part.is_even() {
        odd_part >>= 1;
        twos += 1;
    }

    'round: for _ in 0..ROUNDS {
        let a = rng.gen_biguint_range(&two, &predecessor);
        let mut x = a.modpow(&odd_part, n);
        if x == one || x == predecessor {
            continue;
        }
        for _ in 1..twos {
            x = (&x * &x) % n;
            if x == predecessor {
                continue 'round;
            }
        }
        return false;
    }
    true
}
