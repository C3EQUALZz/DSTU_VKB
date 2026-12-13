mod protocol;

use std::io::{self, Read, Write};
use std::net::Ipv4Addr;

use clap::Parser;
use color_eyre::eyre::{OptionExt, Result, eyre};
use tiny_http::{Header, Method, Request, Response, Server};

use crate::infrastructure::open_browser;
use protocol::{Command, Lab};

const HTML: &str = include_str!("web/index.html");
const CSS: &str = include_str!("web/app.css");
const JS: &str = include_str!("web/app.js");
const THEORY: &str = include_str!("../../../../docs/explanations/electronic_voting/THEORY.md");
const MAX_BODY_BYTES: u64 = 128 * 1024;
const CSP: &str = "default-src 'self'; base-uri 'none'; frame-ancestors 'none'; form-action 'self'";

#[derive(Parser)]
#[command(
    version,
    about = "Учебные протоколы электронного голосования и TLS 1.3"
)]
struct Args {
    /// Использовать заданный локальный порт.
    #[arg(long, default_value_t = 0)]
    port: u16,
    /// Вывести адрес и оставить браузер закрытым.
    #[arg(long)]
    no_browser: bool,
}

pub fn run() -> Result<()> {
    let args = Args::parse();
    let server = Server::http((Ipv4Addr::LOCALHOST, args.port))
        .map_err(|error| eyre!("Не удалось открыть локальный порт: {error}"))?;
    let addr = server
        .server_addr()
        .to_ip()
        .ok_or_eyre("Ожидался адрес TCP")?;
    let host = addr.to_string();
    let origin = format!("http://{host}");

    writeln!(io::stdout().lock(), "{origin}")?;
    if !args.no_browser {
        open_browser(&origin).unwrap_or_else(|error| {
            tracing::warn!(%error, "Откройте показанный адрес в браузере");
        });
    }

    let mut lab = Lab::default();
    for mut request in server.incoming_requests() {
        let response = route(&mut request, &host, &origin, &mut lab);
        if let Err(error) = request.respond(response) {
            tracing::debug!(%error, "Клиент закрыл соединение");
        }
        if lab.shutdown {
            break;
        }
    }
    Ok(())
}

fn route(
    request: &mut Request,
    host: &str,
    origin: &str,
    lab: &mut Lab,
) -> Response<io::Cursor<Vec<u8>>> {
    if header(request, "Host") != Some(host) {
        return reply(
            403,
            "text/plain; charset=utf-8",
            "Откройте адрес из окна программы.",
        );
    }

    match (request.method(), request.url()) {
        (&Method::Get, "/") => reply(200, "text/html; charset=utf-8", HTML),
        (&Method::Get, "/app.css") => reply(200, "text/css; charset=utf-8", CSS),
        (&Method::Get, "/app.js") => reply(200, "text/javascript; charset=utf-8", JS),
        (&Method::Get, "/theory.md") => reply(200, "text/plain; charset=utf-8", THEORY),
        (&Method::Post, "/api") => {
            if header(request, "Origin") != Some(origin) {
                return json_error(403, "Откройте интерфейс по локальному адресу программы.");
            }
            if header(request, "Content-Type") != Some("application/json") {
                return json_error(415, "Ожидается запрос в формате JSON.");
            }
            let mut body = Vec::new();
            if request
                .as_reader()
                .take(MAX_BODY_BYTES + 1)
                .read_to_end(&mut body)
                .is_err()
            {
                return json_error(400, "Не удалось прочитать запрос.");
            }
            if body.len() as u64 > MAX_BODY_BYTES {
                return json_error(413, "Слишком большой запрос.");
            }
            let Ok(command) = serde_json::from_slice::<Command>(&body) else {
                return json_error(400, "Проверьте поля и формат переданных данных.");
            };
            match lab.execute(command) {
                Ok(data) => reply(200, "application/json", data.to_string()),
                Err(message) => json_error(422, &message),
            }
        }
        _ => reply(404, "text/plain; charset=utf-8", "Страница не найдена."),
    }
}

fn header<'a>(request: &'a Request, name: &'static str) -> Option<&'a str> {
    request
        .headers()
        .iter()
        .find(|header| header.field.equiv(name))
        .map(|header| header.value.as_str())
}

fn reply(
    status: u16,
    content_type: &str,
    body: impl Into<Vec<u8>>,
) -> Response<io::Cursor<Vec<u8>>> {
    let mut response = Response::from_data(body).with_status_code(status);
    for (name, value) in [
        ("Content-Type", content_type),
        ("Cache-Control", "no-store"),
        ("Content-Security-Policy", CSP),
        ("X-Content-Type-Options", "nosniff"),
    ] {
        if let Ok(header) = Header::from_bytes(name, value) {
            response.add_header(header);
        }
    }
    response
}

fn json_error(status: u16, message: &str) -> Response<io::Cursor<Vec<u8>>> {
    reply(
        status,
        "application/json",
        serde_json::json!({ "error": message }).to_string(),
    )
}
