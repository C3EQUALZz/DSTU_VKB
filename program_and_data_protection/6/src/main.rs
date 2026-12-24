mod cli;

use clap::Parser;
use crc_lab::application::{BitSource, Experiment};
use froodi::{Container, DefaultScope::App, Inject, instance, registry};
use std::{error::Error, process::ExitCode};
use tracing::{error, info};
use tracing_subscriber::EnvFilter;

/// Одно приложение — один источник и один сценарий. Только здесь известен IoC.
fn container<T: BitSource + Clone + 'static>(source: T) -> Container {
    Container::new(registry! {
        scope(App) [
            provide(instance(source)),
            provide(|Inject(source): Inject<T>| {
                Ok(Experiment::new(source))
            }),
        ]
    })
}

fn run(args: cli::Args) -> Result<(), Box<dyn Error>> {
    let variants = args.variants();
    let tsv = args.tsv;
    let (source, k) = args.input();
    let app = match source {
        cli::Input::Random(bits) => container(bits),
        cli::Input::Supplied(bits) => container(bits),
    };
    let result = app
        .get::<Experiment>()
        .map(|experiment| experiment.run(variants, k));
    app.close();
    cli::print_results(result??, tsv)?;
    info!("Опыт завершён");
    Ok(())
}

fn main() -> ExitCode {
    tracing_subscriber::fmt()
        .with_writer(std::io::stderr)
        .with_ansi(false)
        .with_env_filter(EnvFilter::try_from_default_env().unwrap_or_else(|_| "info".into()))
        .init();
    match run(cli::Args::parse()) {
        Ok(()) => ExitCode::SUCCESS,
        Err(err) => {
            if tracing::enabled!(tracing::Level::ERROR) {
                error!(%err, "Опыт не выполнен");
            } else {
                eprintln!("Ошибка ввода или расчёта. {err}");
            }
            ExitCode::FAILURE
        }
    }
}
