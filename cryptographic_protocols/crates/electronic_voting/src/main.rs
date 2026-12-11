fn main() -> color_eyre::Result<()> {
    shared::logging::init()?;
    electronic_voting::presentation::run()
}
