use serde::Serialize;
use thiserror::Error;

pub const MAX_MESSAGE_BYTES: usize = 2048;

#[derive(Clone, Copy)]
pub enum ServerIdentity {
    Localhost,
    WrongName,
}

#[derive(Serialize)]
#[serde(tag = "status", rename_all = "snake_case")]
pub enum TlsOutcome {
    Exchanged(Box<TlsReport>),
    Rejected {
        expected_name: &'static str,
        reason: String,
    },
}

#[derive(Serialize)]
pub struct TlsReport {
    pub address: String,
    pub version: String,
    pub cipher_suite: String,
    pub key_exchange: String,
    pub client: PeerTrace,
    pub server: PeerTrace,
    pub ca_fingerprint: String,
}

#[derive(Serialize)]
pub struct PeerTrace {
    pub peer_certificate_fingerprint: String,
    pub exporter_fingerprint: String,
    pub handshake_bytes_sent: usize,
    pub received: String,
    pub sent_record_bytes: usize,
    pub sent_record_hex: String,
}

pub trait TlsChannel {
    type Error: std::error::Error;

    fn exchange(
        &self,
        client_message: &str,
        server_message: &str,
        identity: ServerIdentity,
    ) -> Result<TlsOutcome, Self::Error>;
}

#[derive(Error, Debug)]
pub enum TlsExerciseError<E> {
    #[error("Введите непустое сообщение от {0} размером до {MAX_MESSAGE_BYTES} байт UTF-8.")]
    InvalidMessage(&'static str),
    #[error(transparent)]
    Channel(E),
}

pub fn demonstrate<C: TlsChannel>(
    channel: &C,
    client_message: &str,
    server_message: &str,
    identity: ServerIdentity,
) -> Result<TlsOutcome, TlsExerciseError<C::Error>> {
    for (peer, message) in [("клиента", client_message), ("сервера", server_message)]
    {
        if message.trim().is_empty() || message.len() > MAX_MESSAGE_BYTES {
            return Err(TlsExerciseError::InvalidMessage(peer));
        }
    }
    channel
        .exchange(client_message, server_message, identity)
        .map_err(TlsExerciseError::Channel)
}
