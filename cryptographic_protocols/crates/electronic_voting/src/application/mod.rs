use std::collections::BTreeSet;

use num_bigint::BigUint;
use rand::Rng;
use thiserror::Error;

use crate::domain::{
    ballot::{
        self, BallotError, Choice, EncryptedBallot, MAX_VOTERS, Receipt, Tally, Verification,
    },
    rsa::{KeyError, PrivateKey, PublicKey},
};

pub mod tls;

pub const DEFAULT_MASK_MAX: u32 = u32::MAX;
pub const DEMO_MASK_MAX: u32 = 13;

pub struct Voter {
    pub id: u32,
    pub name: String,
    pub public_key: PublicKey,
    pub status: VoterStatus,
}

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum VoterStatus {
    Registered,
    Authenticated,
    Voted,
}

pub struct Authentication {
    pub challenge: BigUint,
    pub answer: BigUint,
    pub recovered: BigUint,
}

pub struct SimulatedVote {
    pub voter_id: u32,
    pub proof: Authentication,
    pub receipt: Receipt,
}

pub struct ManualKey {
    pub p: BigUint,
    pub q: BigUint,
    pub e: BigUint,
}

#[derive(Debug, Error)]
pub enum VotingError {
    #[error("Укажите от 1 до {MAX_VOTERS} избирателей.")]
    RosterSize,
    #[error("Укажите разные имена избирателей. Длина имени — от 1 до 80 символов.")]
    InvalidName,
    #[error("Выберите избирателя из списка.")]
    UnknownVoter,
    #[error("Этот избиратель уже проголосовал.")]
    AlreadyVoted,
    #[error("Сначала пройдите аутентификацию для этого избирателя.")]
    AuthenticationRequired,
    #[error("Ответ избирателя не совпал с одноразовым вызовом.")]
    AuthenticationFailed,
    #[error("Центр уже опубликовал итог. Начните новое голосование.")]
    Closed,
    #[error(transparent)]
    Ballot(#[from] BallotError),
    #[error(transparent)]
    Key(#[from] KeyError),
}

pub struct Election {
    center_key: PrivateKey,
    voters: Vec<Voter>,
    ballots: Vec<EncryptedBallot>,
    tally: Option<Tally>,
    mask_max: u32,
    demo: bool,
}

/// Represents the local exercise. The Center and the voter hold different keys.
pub struct VotingSession {
    election: Election,
    voter_keys: Vec<PrivateKey>,
    simulation: Vec<SimulatedVote>,
}

impl VotingSession {
    pub fn demo(rng: &mut impl Rng) -> Result<Self, VotingError> {
        Self::prepare(
            &[
                "Анна Орлова".into(),
                "Иван Волков".into(),
                "Мария Соколова".into(),
            ],
            Some(ManualKey {
                p: BigUint::from(257u32),
                q: BigUint::from(263u32),
                e: BigUint::from(17u32),
            }),
            DEMO_MASK_MAX,
            true,
            rng,
        )
    }

    pub fn new(
        names: &[String],
        manual: Option<ManualKey>,
        mask_max: u32,
        rng: &mut impl Rng,
    ) -> Result<Self, VotingError> {
        Self::prepare(names, manual, mask_max, false, rng)
    }

    pub fn simulate(total: u32, rng: &mut impl Rng) -> Result<Self, VotingError> {
        if !(1..=MAX_VOTERS).contains(&total) {
            return Err(VotingError::RosterSize);
        }
        let names = (1..=total)
            .map(|id| format!("Участник {id}"))
            .collect::<Vec<_>>();
        let mut session = Self::new(&names, None, DEFAULT_MASK_MAX, rng)?;
        let choices = [Choice::For, Choice::Against, Choice::Abstain];
        for voter_id in 1..=total {
            let proof = session.authenticate(voter_id, rng)?;
            let choice = choices[rng.gen_range(0..choices.len())];
            let receipt = session.cast(voter_id, choice, None, rng)?;
            session.simulation.push(SimulatedVote {
                voter_id,
                proof,
                receipt,
            });
        }
        session.close()?;
        Ok(session)
    }

    fn prepare(
        names: &[String],
        manual: Option<ManualKey>,
        mask_max: u32,
        demo: bool,
        rng: &mut impl Rng,
    ) -> Result<Self, VotingError> {
        let total = u32::try_from(names.len()).map_err(|_| VotingError::RosterSize)?;
        if !(1..=MAX_VOTERS).contains(&total) {
            return Err(VotingError::RosterSize);
        }
        let mut seen = BTreeSet::new();
        let names = names.iter().map(|name| name.trim()).collect::<Vec<_>>();
        for name in &names {
            if !(1..=80).contains(&name.chars().count())
                || name.chars().any(char::is_control)
                || !seen.insert(
                    name.split_whitespace()
                        .collect::<Vec<_>>()
                        .join(" ")
                        .to_lowercase(),
                )
            {
                return Err(VotingError::InvalidName);
            }
        }
        if mask_max < 5 {
            return Err(BallotError::MaskBound.into());
        }
        let center_key = if let Some(ManualKey { p, q, e }) = manual {
            PrivateKey::from_primes(&p, &q, e, rng)?
        } else {
            let bits = ballot::product_bound(total, mask_max).bits().max(384);
            PrivateKey::generate(bits.div_ceil(2) + 1, rng)
        };
        ballot::check_capacity(center_key.public_key(), total, mask_max)?;

        let voter_keys = (0..total)
            .map(|_| PrivateKey::generate(128, rng))
            .collect::<Vec<_>>();
        let voters = names
            .into_iter()
            .zip(&voter_keys)
            .zip(1..=total)
            .map(|((name, key), id)| Voter {
                id,
                name: name.into(),
                public_key: key.public_key().clone(),
                status: VoterStatus::Registered,
            })
            .collect();
        tracing::info!(
            voters = total,
            modulus_bits = center_key.public_key().modulus().bits(),
            "Центр подготовил голосование"
        );
        Ok(Self {
            election: Election {
                center_key,
                voters,
                ballots: Vec::new(),
                tally: None,
                mask_max,
                demo,
            },
            voter_keys,
            simulation: Vec::new(),
        })
    }

    pub fn election(&self) -> &Election {
        &self.election
    }

    pub fn simulation(&self) -> &[SimulatedVote] {
        &self.simulation
    }

    pub fn authenticate(
        &mut self,
        voter_id: u32,
        rng: &mut impl Rng,
    ) -> Result<Authentication, VotingError> {
        let index = self.election.available_voter(voter_id)?;
        let voter = &mut self.election.voters[index];
        let challenge = voter.public_key.challenge(rng);
        let answer = self.voter_keys[index].apply(&challenge);
        let recovered = voter.public_key.apply(&answer);
        if !voter.public_key.accepts_answer(&challenge, &answer) {
            return Err(VotingError::AuthenticationFailed);
        }
        voter.status = VoterStatus::Authenticated;
        tracing::info!(voter_id, "Центр подтвердил ответ на одноразовый вызов");
        Ok(Authentication {
            challenge,
            answer,
            recovered,
        })
    }

    pub fn cast(
        &mut self,
        voter_id: u32,
        choice: Choice,
        mask: Option<u32>,
        rng: &mut impl Rng,
    ) -> Result<Receipt, VotingError> {
        let index = self.election.available_voter(voter_id)?;
        if self.election.voters[index].status != VoterStatus::Authenticated {
            return Err(VotingError::AuthenticationRequired);
        }
        let receipt = ballot::encrypt(
            self.election.public_key(),
            choice,
            mask,
            self.election.mask_max,
            rng,
        )?;
        self.election.ballots.push(EncryptedBallot {
            voter_id,
            ciphertext: receipt.encrypted.clone(),
        });
        self.election.voters[index].status = VoterStatus::Voted;
        tracing::info!(voter_id, "Центр принял зашифрованный бюллетень");
        Ok(receipt)
    }

    pub fn close(&mut self) -> Result<(), VotingError> {
        self.election.ensure_open()?;
        let tally = ballot::count(&self.election.center_key, &self.election.ballots)?;
        tracing::info!(
            voters = self.election.ballots.len(),
            "Центр подсчитал и опубликовал итог"
        );
        self.election.tally = Some(tally);
        Ok(())
    }
}

impl Election {
    fn ensure_open(&self) -> Result<(), VotingError> {
        if self.tally.is_some() {
            return Err(VotingError::Closed);
        }
        Ok(())
    }

    fn available_voter(&self, voter_id: u32) -> Result<usize, VotingError> {
        self.ensure_open()?;
        let index = voter_id.checked_sub(1).ok_or(VotingError::UnknownVoter)? as usize;
        let voter = self.voters.get(index).ok_or(VotingError::UnknownVoter)?;
        if voter.status == VoterStatus::Voted {
            return Err(VotingError::AlreadyVoted);
        }
        Ok(index)
    }

    pub fn public_key(&self) -> &PublicKey {
        self.center_key.public_key()
    }

    pub fn voters(&self) -> &[Voter] {
        &self.voters
    }

    pub fn ballots(&self) -> &[EncryptedBallot] {
        &self.ballots
    }

    pub fn tally(&self) -> Option<&Tally> {
        self.tally.as_ref()
    }

    pub fn verify(&self) -> Option<Verification> {
        self.tally()
            .map(|tally| ballot::verify(self.public_key(), self.ballots(), tally))
    }

    pub fn mask_max(&self) -> u32 {
        self.mask_max
    }

    pub fn is_demo(&self) -> bool {
        self.demo
    }
}
