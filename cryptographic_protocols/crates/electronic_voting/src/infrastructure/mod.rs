use std::{io, process::Command};

pub mod tls;

pub fn open_browser(url: &str) -> io::Result<()> {
    #[cfg(target_os = "windows")]
    let command = ("rundll32.exe", &["url.dll,FileProtocolHandler", url][..]);
    #[cfg(target_os = "macos")]
    let command = ("open", &[url][..]);
    #[cfg(not(any(target_os = "windows", target_os = "macos")))]
    let command = ("xdg-open", &[url][..]);

    Command::new(command.0).args(command.1).spawn()?;
    Ok(())
}
