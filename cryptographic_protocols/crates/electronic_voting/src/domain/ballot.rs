use num_bigint::BigUint;
use num_traits::{One, Zero};
use rand::Rng;
use thiserror::Error;

use super::rsa::{PrivateKey, PublicKey, is_prime};

pub const MAX_VOTERS: u32 = 32;

#[derive(Clone, Copy)]
pub enum Choice {
    For,
    Against,
    Abstain,
}

impl Choice {
    pub fn code(self) -> u32 {
        match self {
            Self::For => 2,
            Self::Against => 3,
            Self::Abstain => 1,
        }
    }
}

pub struct Receipt {
    pub code: u32,
    pub mask: u32,
    pub masked: BigUint,
    pub encrypted: BigUint,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct EncryptedBallot {
    pub voter_id: u32,
    pub ciphertext: BigUint,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Counts {
    pub votes_for: u32,
    pub against: u32,
    pub abstained: u32,
}

pub struct Tally {
    pub counts: Counts,
    pub control: BigUint,
}

pub struct Verification {
    pub reconstructed: BigUint,
    pub encrypted_reconstruction: BigUint,
    pub encrypted_product: BigUint,
    pub checks: Vec<Check>,
}

pub struct Check {
    pub label: &'static str,
    pub passed: bool,
}

#[derive(Debug, Error)]
pub enum BallotError {
    #[error("Граница затеняющего множителя должна быть не меньше 5.")]
    MaskBound,
    #[error("Введите простое число от 5 до {0} включительно.")]
    InvalidMask(u32),
    #[error(
        "Для {voters} участников и заданной границы затенения модуль m должен превышать {bound}."
    )]
    InsufficientModulus { voters: u32, bound: BigUint },
    #[error("Для подведения итогов нужен хотя бы один принятый бюллетень.")]
    Empty,
    #[error("Произведение бюллетеней не соответствует числу проголосовавших.")]
    InvalidAggregate,
}

pub fn product_bound(voters: u32, mask_max: u32) -> BigUint {
    (BigUint::from(mask_max) * 3u32).pow(voters)
}

pub fn check_capacity(
    public_key: &PublicKey,
    voters: u32,
    mask_max: u32,
) -> Result<(), BallotError> {
    if mask_max < 5 {
        return Err(BallotError::MaskBound);
    }
    let bound = product_bound(voters, mask_max);
    if &bound >= public_key.modulus() {
        return Err(BallotError::InsufficientModulus { voters, bound });
    }
    Ok(())
}

pub fn encrypt(
    public_key: &PublicKey,
    choice: Choice,
    mask: Option<u32>,
    mask_max: u32,
    rng: &mut impl Rng,
) -> Result<Receipt, BallotError> {
    if mask_max < 5 {
        return Err(BallotError::MaskBound);
    }
    let mask = if let Some(mask) = mask {
        if !(5..=mask_max).contains(&mask) || !is_prime(&BigUint::from(mask), rng) {
            return Err(BallotError::InvalidMask(mask_max));
        }
        mask
    } else {
        loop {
            let candidate = rng.gen_range(5..=mask_max);
            if is_prime(&BigUint::from(candidate), rng) {
                break candidate;
            }
        }
    };
    let code = choice.code();
    let masked = BigUint::from(mask) * code;
    let encrypted = public_key.apply(&masked);
    Ok(Receipt {
        code,
        mask,
        masked,
        encrypted,
    })
}

pub fn encrypted_product(public_key: &PublicKey, ballots: &[EncryptedBallot]) -> BigUint {
    ballots.iter().fold(BigUint::one(), |product, ballot| {
        product * &ballot.ciphertext % public_key.modulus()
    })
}

pub fn count(key: &PrivateKey, ballots: &[EncryptedBallot]) -> Result<Tally, BallotError> {
    let total = u32::try_from(ballots.len()).map_err(|_| BallotError::InvalidAggregate)?;
    if total == 0 {
        return Err(BallotError::Empty);
    }
    let product = encrypted_product(key.public_key(), ballots);
    let mut control = key.apply(&product);
    if control.is_zero() {
        return Err(BallotError::InvalidAggregate);
    }
    let votes_for = extract_power(&mut control, 2);
    let against = extract_power(&mut control, 3);
    let abstained = total
        .checked_sub(votes_for + against)
        .ok_or(BallotError::InvalidAggregate)?;
    Ok(Tally {
        counts: Counts {
            votes_for,
            against,
            abstained,
        },
        control,
    })
}

fn extract_power(value: &mut BigUint, base: u32) -> u32 {
    let mut exponent = 0;
    while &*value % base == BigUint::ZERO {
        *value /= base;
        exponent += 1;
    }
    exponent
}

pub fn verify(public_key: &PublicKey, ballots: &[EncryptedBallot], tally: &Tally) -> Verification {
    let counts = tally.counts;
    let valid_counts =
        u64::from(counts.votes_for) + u64::from(counts.against) + u64::from(counts.abstained)
            == ballots.len() as u64;
    let reconstructed = if valid_counts && ballots.len() <= MAX_VOTERS as usize {
        BigUint::from(2u32).pow(counts.votes_for)
            * BigUint::from(3u32).pow(counts.against)
            * &tally.control
    } else {
        BigUint::ZERO
    };
    let mut seen = std::collections::BTreeSet::new();
    let valid_registry = !ballots.is_empty()
        && ballots.len() <= MAX_VOTERS as usize
        && ballots.iter().all(|ballot| {
            ballot.voter_id > 0
                && ballot.voter_id <= MAX_VOTERS
                && seen.insert(ballot.voter_id)
                && !ballot.ciphertext.is_zero()
                && &ballot.ciphertext < public_key.modulus()
        });
    let valid_control = !tally.control.is_zero()
        && &tally.control % 2u32 != BigUint::ZERO
        && &tally.control % 3u32 != BigUint::ZERO;
    let product = encrypted_product(public_key, ballots);
    let encrypted_reconstruction = public_key.apply(&reconstructed);
    Verification {
        checks: vec![
            Check {
                label: "В реестре допустимые бюллетени и уникальные номера избирателей",
                passed: valid_registry,
            },
            Check {
                label: "Сумма голосов равна числу бюллетеней",
                passed: valid_counts,
            },
            Check {
                label: "R положительно и не делится на 2 или 3",
                passed: valid_control,
            },
            Check {
                label: "Восстановленное Q находится в диапазоне 0 < Q < m",
                passed: !reconstructed.is_zero() && &reconstructed < public_key.modulus(),
            },
            Check {
                label: "Qᵉ mod m совпадает с произведением шифртекстов по модулю m",
                passed: encrypted_reconstruction == product,
            },
        ],
        reconstructed,
        encrypted_reconstruction,
        encrypted_product: product,
    }
}
