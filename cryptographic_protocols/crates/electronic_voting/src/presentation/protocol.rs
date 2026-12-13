use num_bigint::BigUint;
use rand::rngs::OsRng;
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};

use crate::{
    application::{
        Authentication, DEFAULT_MASK_MAX, Election, ManualKey, VoterStatus, VotingSession, tls,
    },
    domain::{
        ballot::{self, Choice, Counts, EncryptedBallot, MAX_VOTERS, Receipt, Tally, Verification},
        rsa::PublicKey,
    },
    infrastructure::tls::LocalTls,
};

const RECORD_VERSION: u32 = 1;
const MAX_NUMBER_DIGITS: usize = 650;
const MAX_FACTOR_DIGITS: usize = 320;

#[derive(Default)]
pub struct Lab {
    session: Option<VotingSession>,
    pub shutdown: bool,
}

#[derive(Deserialize)]
#[serde(tag = "action", rename_all = "snake_case")]
pub enum Command {
    State,
    Demo,
    Simulate {
        participants: u32,
    },
    Setup {
        names: Vec<String>,
        manual: Option<ManualParameters>,
    },
    Authenticate {
        voter_id: u32,
    },
    Cast {
        voter_id: u32,
        choice: ChoiceInput,
        mask: Option<u32>,
    },
    Close,
    Verify {
        publication: Publication,
    },
    Tls {
        client_message: String,
        server_message: String,
        #[serde(default)]
        wrong_name: bool,
    },
    Shutdown,
}

#[derive(Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ChoiceInput {
    For,
    Against,
    Abstain,
}

#[derive(Deserialize)]
pub struct ManualParameters {
    p: String,
    q: String,
    e: String,
    mask_max: u32,
}

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Publication {
    version: u32,
    key: PublicKeyData,
    ballots: Vec<BallotData>,
    result: ResultData,
}

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
struct PublicKeyData {
    m: String,
    e: String,
}

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
struct BallotData {
    voter_id: u32,
    name: String,
    f: String,
}

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
struct ResultData {
    votes_for: u32,
    against: u32,
    abstained: u32,
    control: String,
}

impl Lab {
    pub fn execute(&mut self, command: Command) -> Result<Value, String> {
        let mut rng = OsRng;
        match command {
            Command::State => Ok(self.state()),
            Command::Demo => {
                self.session = Some(VotingSession::demo(&mut rng).map_err(|err| err.to_string())?);
                Ok(self.state())
            }
            Command::Simulate { participants } => {
                let session = VotingSession::simulate(participants, &mut rng)
                    .map_err(|err| err.to_string())?;
                self.session = Some(session);
                Ok(self.state())
            }
            Command::Setup { names, manual } => {
                let (key, mask_max) = if let Some(params) = manual {
                    let key = ManualKey {
                        p: number(&params.p, "p", MAX_FACTOR_DIGITS)?,
                        q: number(&params.q, "q", MAX_FACTOR_DIGITS)?,
                        e: number(&params.e, "e", MAX_NUMBER_DIGITS)?,
                    };
                    (Some(key), params.mask_max)
                } else {
                    (None, DEFAULT_MASK_MAX)
                };
                self.session = Some(
                    VotingSession::new(&names, key, mask_max, &mut rng)
                        .map_err(|err| err.to_string())?,
                );
                Ok(self.state())
            }
            Command::Authenticate { voter_id } => {
                let proof = self
                    .session()?
                    .authenticate(voter_id, &mut rng)
                    .map_err(|err| err.to_string())?;
                Ok(json!({
                    "state": self.state(),
                    "proof": auth_data(&proof),
                }))
            }
            Command::Cast {
                voter_id,
                choice,
                mask,
            } => {
                let receipt = self
                    .session()?
                    .cast(voter_id, choice.into(), mask, &mut rng)
                    .map_err(|err| err.to_string())?;
                Ok(json!({
                    "state": self.state(),
                    "receipt": receipt_data(&receipt),
                }))
            }
            Command::Close => {
                self.session()?.close().map_err(|err| err.to_string())?;
                Ok(self.state())
            }
            Command::Verify { publication } => {
                let report = publication.verify()?;
                tracing::info!(
                    passed = report["valid"].as_bool(),
                    "Выполнена публичная проверка подсчёта"
                );
                Ok(report)
            }
            Command::Tls {
                client_message,
                server_message,
                wrong_name,
            } => {
                let identity = if wrong_name {
                    tls::ServerIdentity::WrongName
                } else {
                    tls::ServerIdentity::Localhost
                };
                let outcome =
                    tls::demonstrate(&LocalTls, &client_message, &server_message, identity)
                        .map_err(|err| err.to_string())?;
                tracing::info!(
                    exchanged = matches!(&outcome, tls::TlsOutcome::Exchanged(_)),
                    "Завершён учебный сеанс TLS"
                );
                serde_json::to_value(outcome).map_err(|err| err.to_string())
            }
            Command::Shutdown => {
                self.shutdown = true;
                Ok(json!({}))
            }
        }
    }

    fn session(&mut self) -> Result<&mut VotingSession, String> {
        self.session
            .as_mut()
            .ok_or_else(|| "Сначала подготовьте голосование.".into())
    }

    fn state(&self) -> Value {
        let Some(session) = self.session.as_ref() else {
            return json!({ "phase": "setup" });
        };
        let election = session.election();
        let voters = election.voters().iter().map(|voter| {
            let status = match voter.status {
                VoterStatus::Registered => "registered",
                VoterStatus::Authenticated => "authenticated",
                VoterStatus::Voted => "voted",
            };
            json!({ "id": voter.id, "name": voter.name, "status": status, "key": PublicKeyData::from(&voter.public_key) })
        }).collect::<Vec<_>>();
        let publication = election
            .tally()
            .map(|tally| Publication::new(election, tally));
        let verification = election.verify().as_ref().map(verification_data);
        let trace = session
            .simulation()
            .iter()
            .map(|vote| {
                json!({
                    "voter_id": vote.voter_id,
                    "proof": auth_data(&vote.proof),
                    "receipt": receipt_data(&vote.receipt),
                })
            })
            .collect::<Vec<_>>();
        json!({
            "phase": if publication.is_some() { "closed" } else { "voting" },
            "voters": voters,
            "demo": election.is_demo(),
            "key": PublicKeyData::from(election.public_key()),
            "mask_max": election.mask_max(),
            "accepted": election.ballots().len(),
            "publication": publication,
            "verification": verification,
            "simulation_trace": trace,
        })
    }
}

impl From<ChoiceInput> for Choice {
    fn from(choice: ChoiceInput) -> Self {
        match choice {
            ChoiceInput::For => Self::For,
            ChoiceInput::Against => Self::Against,
            ChoiceInput::Abstain => Self::Abstain,
        }
    }
}

impl From<&PublicKey> for PublicKeyData {
    fn from(key: &PublicKey) -> Self {
        Self {
            m: key.modulus().to_string(),
            e: key.exponent().to_string(),
        }
    }
}

impl Publication {
    fn new(election: &Election, tally: &Tally) -> Self {
        let ballots = election
            .ballots()
            .iter()
            .filter_map(|ballot| {
                let voter = election.voters().get((ballot.voter_id - 1) as usize)?;
                Some(BallotData {
                    voter_id: voter.id,
                    name: voter.name.clone(),
                    f: ballot.ciphertext.to_string(),
                })
            })
            .collect();
        Self {
            version: RECORD_VERSION,
            key: election.public_key().into(),
            ballots,
            result: ResultData {
                votes_for: tally.counts.votes_for,
                against: tally.counts.against,
                abstained: tally.counts.abstained,
                control: tally.control.to_string(),
            },
        }
    }

    fn verify(self) -> Result<Value, String> {
        if self.version != RECORD_VERSION {
            return Err("Эта версия протокола публикации не поддерживается.".into());
        }
        if self.ballots.len() > MAX_VOTERS as usize {
            return Err(format!(
                "В публикации должно быть не больше {MAX_VOTERS} бюллетеней."
            ));
        }
        let key = PublicKey::new(
            number(&self.key.m, "m", MAX_NUMBER_DIGITS)?,
            number(&self.key.e, "e", MAX_NUMBER_DIGITS)?,
        )
        .map_err(|err| err.to_string())?;
        let ballots = self
            .ballots
            .iter()
            .map(|ballot| {
                Ok(EncryptedBallot {
                    voter_id: ballot.voter_id,
                    ciphertext: number(&ballot.f, "f", MAX_NUMBER_DIGITS)?,
                })
            })
            .collect::<Result<Vec<_>, String>>()?;
        let tally = Tally {
            counts: Counts {
                votes_for: self.result.votes_for,
                against: self.result.against,
                abstained: self.result.abstained,
            },
            control: number(&self.result.control, "R", MAX_NUMBER_DIGITS)?,
        };
        Ok(verification_data(&ballot::verify(&key, &ballots, &tally)))
    }
}

fn auth_data(proof: &Authentication) -> Value {
    json!({
        "s": proof.challenge.to_string(),
        "g": proof.answer.to_string(),
        "s_recovered": proof.recovered.to_string(),
    })
}

fn receipt_data(receipt: &Receipt) -> Value {
    json!({
        "b": receipt.code,
        "q": receipt.mask,
        "t": receipt.masked.to_string(),
        "f": receipt.encrypted.to_string(),
    })
}

fn verification_data(report: &Verification) -> Value {
    let valid = report.checks.iter().all(|check| check.passed);
    let checks = report
        .checks
        .iter()
        .map(|check| json!({ "label": check.label, "passed": check.passed }))
        .collect::<Vec<_>>();
    json!({
        "valid": valid,
        "q": report.reconstructed.to_string(),
        "encrypted_q": report.encrypted_reconstruction.to_string(),
        "f": report.encrypted_product.to_string(),
        "checks": checks,
    })
}

fn number(input: &str, field: &str, max_digits: usize) -> Result<BigUint, String> {
    let input = input.trim();
    if !(1..=max_digits).contains(&input.len()) || !input.bytes().all(|byte| byte.is_ascii_digit())
    {
        return Err(format!(
            "Поле {field} должно содержать от 1 до {max_digits} десятичных цифр."
        ));
    }
    input
        .parse()
        .map_err(|_| format!("Не удалось прочитать число {field}."))
}
