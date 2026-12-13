use std::{
    io::{self, Read, Write},
    net::{Ipv4Addr, TcpListener, TcpStream},
    sync::Arc,
    thread,
    time::Duration,
};

use rcgen::{
    BasicConstraints, Certificate, CertificateParams, DnType, ExtendedKeyUsagePurpose, IsCa,
    KeyPair, KeyUsagePurpose,
};
use rustls::{
    CertificateError, ClientConfig, ClientConnection, CommonState, RootCertStore, ServerConfig,
    ServerConnection, StreamOwned,
    pki_types::{CertificateDer, PrivateKeyDer, PrivatePkcs8KeyDer, ServerName},
    server::WebPkiClientVerifier,
};
use sha2::{Digest, Sha256};
use thiserror::Error;
use time::OffsetDateTime;

use crate::application::tls::{
    MAX_MESSAGE_BYTES, PeerTrace, ServerIdentity, TlsChannel, TlsOutcome, TlsReport,
};

const IO_TIMEOUT: Duration = Duration::from_secs(5);
const SERVER_NAME: &str = "localhost";
const WRONG_SERVER_NAME: &str = "other.localhost";
const EXPORTER_LABEL: &[u8] = b"EXPORTER-DSTU-TLS-Lab";

pub struct LocalTls;

#[derive(Debug, Error)]
pub enum LocalTlsError {
    #[error("Не удалось создать сертификат TLS: {0}")]
    Certificate(#[from] rcgen::Error),
    #[error("Ошибка конфигурации TLS: {0}")]
    Configuration(#[from] rustls::Error),
    #[error("Ошибка проверки сертификатов клиента: {0}")]
    ClientVerifier(#[from] rustls::server::VerifierBuilderError),
    #[error("Ошибка локального соединения TLS: {0}")]
    Io(#[from] io::Error),
    #[error("TLS-сервер остановился во время обмена.")]
    ServerStopped,
    #[error("TLS не подтвердил параметры и сертификаты сторон.")]
    IncompleteHandshake,
    #[error("Проверочные отпечатки сеанса TLS различаются.")]
    ExporterMismatch,
}

impl TlsChannel for LocalTls {
    type Error = LocalTlsError;

    fn exchange(
        &self,
        client_message: &str,
        server_message: &str,
        identity: ServerIdentity,
    ) -> Result<TlsOutcome, LocalTlsError> {
        let (client_config, server_config, ca_fingerprint) = configuration()?;
        let listener = TcpListener::bind((Ipv4Addr::LOCALHOST, 0))?;
        let address = listener.local_addr()?;
        let client_socket = TcpStream::connect_timeout(&address, IO_TIMEOUT)?;
        let (server_socket, _) = listener.accept()?;
        drop(listener);
        let expected_name = match identity {
            ServerIdentity::Localhost => SERVER_NAME,
            ServerIdentity::WrongName => WRONG_SERVER_NAME,
        };
        let name =
            ServerName::try_from(expected_name).map_err(|_| LocalTlsError::IncompleteHandshake)?;
        let client = StreamOwned::new(
            ClientConnection::new(Arc::new(client_config), name)?,
            Wire::new(client_socket)?,
        );
        let server = StreamOwned::new(
            ServerConnection::new(Arc::new(server_config))?,
            Wire::new(server_socket)?,
        );

        thread::scope(|scope| {
            let server = thread::Builder::new()
                .name("tls-lab-server".into())
                .spawn_scoped(scope, move || serve(server, server_message))?;
            let client_result = connect(client, client_message);
            let server_result = server.join().map_err(|_| LocalTlsError::ServerStopped)?;
            let Some((client, version, cipher_suite, key_exchange)) = client_result? else {
                return Ok(TlsOutcome::Rejected {
                    expected_name,
                    reason: "Имя сервера отсутствует в сертификате localhost.".into(),
                });
            };
            let server = server_result?;
            if client.exporter_fingerprint != server.exporter_fingerprint {
                return Err(LocalTlsError::ExporterMismatch);
            }
            Ok(TlsOutcome::Exchanged(Box::new(TlsReport {
                address: address.to_string(),
                version,
                cipher_suite,
                key_exchange,
                client,
                server,
                ca_fingerprint,
            })))
        })
    }
}

fn configuration() -> Result<(ClientConfig, ServerConfig, String), LocalTlsError> {
    let ca_key = KeyPair::generate()?;
    let mut ca_params = certificate_params("DSTU TLS Lab CA", vec![])?;
    ca_params.is_ca = IsCa::Ca(BasicConstraints::Constrained(0));
    ca_params.key_usages = vec![KeyUsagePurpose::KeyCertSign];
    let ca = ca_params.self_signed(&ca_key)?;

    let (server_cert, server_key) = leaf(
        SERVER_NAME,
        vec![SERVER_NAME.into()],
        ExtendedKeyUsagePurpose::ServerAuth,
        &ca,
        &ca_key,
    )?;
    let (client_cert, client_key) = leaf(
        "DSTU TLS Lab Client",
        vec![],
        ExtendedKeyUsagePurpose::ClientAuth,
        &ca,
        &ca_key,
    )?;
    let mut roots = RootCertStore::empty();
    roots.add(ca.der().clone())?;
    #[expect(
        deprecated,
        reason = "The lab demonstrates classical X25519, which ring supports on every release target."
    )]
    let mut provider = rustls::crypto::ring::default_provider();
    provider.kx_groups = vec![rustls::crypto::ring::kx_group::X25519];
    provider.cipher_suites = vec![rustls::crypto::ring::cipher_suite::TLS13_AES_128_GCM_SHA256];
    let provider = Arc::new(provider);
    let verifier =
        WebPkiClientVerifier::builder_with_provider(Arc::new(roots.clone()), Arc::clone(&provider))
            .build()?;
    let mut server = ServerConfig::builder_with_provider(Arc::clone(&provider))
        .with_protocol_versions(&[&rustls::version::TLS13])?
        .with_client_cert_verifier(verifier)
        .with_single_cert(vec![server_cert], server_key)?;
    server.send_tls13_tickets = 0;
    let mut client = ClientConfig::builder_with_provider(provider)
        .with_protocol_versions(&[&rustls::version::TLS13])?
        .with_root_certificates(roots)
        .with_client_auth_cert(vec![client_cert], client_key)?;
    client.resumption = rustls::client::Resumption::disabled();
    Ok((client, server, fingerprint(ca.der().as_ref())))
}

fn certificate_params(name: &str, aliases: Vec<String>) -> Result<CertificateParams, rcgen::Error> {
    let mut params = CertificateParams::new(aliases)?;
    let now = OffsetDateTime::now_utc();
    params.not_before = now - time::Duration::minutes(5);
    params.not_after = now + time::Duration::hours(1);
    params.distinguished_name.push(DnType::CommonName, name);
    Ok(params)
}

fn leaf(
    name: &str,
    aliases: Vec<String>,
    usage: ExtendedKeyUsagePurpose,
    ca: &Certificate,
    ca_key: &KeyPair,
) -> Result<(CertificateDer<'static>, PrivateKeyDer<'static>), rcgen::Error> {
    let mut params = certificate_params(name, aliases)?;
    params.extended_key_usages = vec![usage];
    params.key_usages = vec![KeyUsagePurpose::DigitalSignature];
    let key = KeyPair::generate()?;
    let certificate = params.signed_by(&key, ca, ca_key)?;
    Ok((
        certificate.der().clone(),
        PrivatePkcs8KeyDer::from(key.serialize_der()).into(),
    ))
}

fn serve(
    mut stream: StreamOwned<ServerConnection, Wire>,
    response: &str,
) -> Result<PeerTrace, LocalTlsError> {
    let (_, handshake_bytes) = stream.conn.complete_io(&mut stream.sock)?;
    stream.sock.sent.clear();
    let request = read_message(&mut stream)?;
    write_message(&mut stream, response)?;
    let record = std::mem::take(&mut stream.sock.sent);
    wait_for_close(&mut stream)?;
    stream.conn.send_close_notify();
    stream.flush()?;
    trace(
        &stream.conn,
        stream
            .conn
            .export_keying_material([0u8; 32], EXPORTER_LABEL, None)?,
        handshake_bytes,
        request,
        &record,
    )
}

fn connect(
    mut stream: StreamOwned<ClientConnection, Wire>,
    request: &str,
) -> Result<Option<(PeerTrace, String, String, String)>, LocalTlsError> {
    let handshake_bytes = match stream.conn.complete_io(&mut stream.sock) {
        Ok((_, bytes)) => bytes,
        Err(error) if name_mismatch(&error) => return Ok(None),
        Err(error) => return Err(error.into()),
    };
    stream.sock.sent.clear();
    let version = stream
        .conn
        .protocol_version()
        .ok_or(LocalTlsError::IncompleteHandshake)?;
    let suite = stream
        .conn
        .negotiated_cipher_suite()
        .ok_or(LocalTlsError::IncompleteHandshake)?;
    let group = stream
        .conn
        .negotiated_key_exchange_group()
        .ok_or(LocalTlsError::IncompleteHandshake)?;
    write_message(&mut stream, request)?;
    let record = std::mem::take(&mut stream.sock.sent);
    let response = read_message(&mut stream)?;
    stream.conn.send_close_notify();
    stream.flush()?;
    wait_for_close(&mut stream)?;
    let client = trace(
        &stream.conn,
        stream
            .conn
            .export_keying_material([0u8; 32], EXPORTER_LABEL, None)?,
        handshake_bytes,
        response,
        &record,
    )?;
    Ok(Some((
        client,
        format!("{version:?}"),
        format!("{:?}", suite.suite()),
        format!("{:?}", group.name()),
    )))
}

fn name_mismatch(error: &io::Error) -> bool {
    matches!(
        error
            .get_ref()
            .and_then(|source| source.downcast_ref::<rustls::Error>()),
        Some(rustls::Error::InvalidCertificate(
            CertificateError::NotValidForName | CertificateError::NotValidForNameContext { .. }
        ))
    )
}

fn trace(
    state: &CommonState,
    exported: [u8; 32],
    handshake_bytes_sent: usize,
    received: String,
    record: &[u8],
) -> Result<PeerTrace, LocalTlsError> {
    let peer = state
        .peer_certificates()
        .and_then(|chain| chain.first())
        .ok_or(LocalTlsError::IncompleteHandshake)?;
    Ok(PeerTrace {
        peer_certificate_fingerprint: fingerprint(peer.as_ref()),
        exporter_fingerprint: fingerprint(&exported),
        handshake_bytes_sent,
        received,
        sent_record_bytes: record.len(),
        sent_record_hex: hex(record),
    })
}

fn wait_for_close(stream: &mut impl Read) -> io::Result<()> {
    if stream.read(&mut [0])? != 0 {
        return Err(io::Error::new(
            io::ErrorKind::InvalidData,
            "Получены лишние данные TLS.",
        ));
    }
    Ok(())
}

fn write_message(stream: &mut impl Write, message: &str) -> io::Result<()> {
    let length = u16::try_from(message.len()).map_err(io::Error::other)?;
    let mut frame = Vec::with_capacity(message.len() + 2);
    frame.extend_from_slice(&length.to_be_bytes());
    frame.extend_from_slice(message.as_bytes());
    stream.write_all(&frame)?;
    stream.flush()
}

fn read_message(stream: &mut impl Read) -> io::Result<String> {
    let mut length = [0; 2];
    stream.read_exact(&mut length)?;
    let length = usize::from(u16::from_be_bytes(length));
    if !(1..=MAX_MESSAGE_BYTES).contains(&length) {
        return Err(io::Error::new(
            io::ErrorKind::InvalidData,
            "Недопустимый размер сообщения.",
        ));
    }
    let mut bytes = vec![0; length];
    stream.read_exact(&mut bytes)?;
    String::from_utf8(bytes).map_err(|error| io::Error::new(io::ErrorKind::InvalidData, error))
}

fn fingerprint(bytes: &[u8]) -> String {
    hex(&Sha256::digest(bytes))
}

fn hex(bytes: &[u8]) -> String {
    bytes.iter().map(|byte| format!("{byte:02x}")).collect()
}

struct Wire {
    socket: TcpStream,
    sent: Vec<u8>,
}

impl Wire {
    fn new(socket: TcpStream) -> io::Result<Self> {
        socket.set_read_timeout(Some(IO_TIMEOUT))?;
        socket.set_write_timeout(Some(IO_TIMEOUT))?;
        socket.set_nodelay(true)?;
        Ok(Self {
            socket,
            sent: Vec::new(),
        })
    }
}

impl Read for Wire {
    fn read(&mut self, buffer: &mut [u8]) -> io::Result<usize> {
        self.socket.read(buffer)
    }
}

impl Write for Wire {
    fn write(&mut self, bytes: &[u8]) -> io::Result<usize> {
        let sent = self.socket.write(bytes)?;
        self.sent.extend_from_slice(&bytes[..sent]);
        Ok(sent)
    }

    fn flush(&mut self) -> io::Result<()> {
        self.socket.flush()
    }
}
