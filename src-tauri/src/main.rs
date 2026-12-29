//! The desktop window of mvot. It belongs to the checkout that it was built in.
//!
//! bin/desktop runs the servers. It stops them when its stdin closes, which the system does
//! when this process ends, however it ends.
// ponytail: only works with this checkout, its Ruby and its PostgreSQL. Bundle them if mvot has to run on other Macs.

use std::io::{BufRead, BufReader};
use std::process::{Child, Command, Stdio};
use tauri::webview::{NewWindowResponse, WebviewWindow, WebviewWindowBuilder};
use tauri::{Url, WebviewUrl};

const PROJECT: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/..");
const PORT: u16 = 47315;

fn belongs_to_mvot(url: &Url) -> bool {
    let page =
        url.scheme() == "http" && url.host_str() == Some("localhost") && url.port() == Some(PORT);
    page || matches!(url.scheme(), "tauri" | "about")
}

/// Pages can hold any link, and `open` also starts programs. So only these kinds are passed on.
fn may_open(url: &Url) -> bool {
    let opens_note = url.scheme() == "obsidian" && url.host_str() == Some("open");
    opens_note || matches!(url.scheme(), "http" | "https" | "mailto" | "skim")
}

fn open_outside(url: &Url) {
    if may_open(url) {
        let _ = Command::new("open").arg(url.as_str()).spawn();
    }
}

fn start_servers() -> std::io::Result<Child> {
    Command::new(format!("{PROJECT}/bin/desktop"))
        .env("PORT", PORT.to_string())
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
}

/// Opens mvot when bin/desktop says "ready". Anything else that it says is the reason why it stopped.
fn follow(window: &WebviewWindow) {
    let mut message = String::new();
    match start_servers() {
        Ok(mut servers) => {
            for line in BufReader::new(servers.stdout.take().unwrap())
                .lines()
                .map_while(Result::ok)
            {
                if line == "ready" {
                    let _ = window.navigate(format!("http://localhost:{PORT}/").parse().unwrap());
                } else {
                    message += &format!("{line}\n");
                }
            }
            if message.is_empty() {
                message = format!("The mvot server has stopped. Please start mvot again.\nDetails: {PROJECT}/log/desktop.log");
            }
        }
        Err(error) => message = format!("{PROJECT}/bin/desktop cannot be started: {error}"),
    }
    let _ = window.eval(format!(
        "document.body.innerText = {}",
        serde_json::json!(message)
    ));
}

fn main() {
    tauri::Builder::default()
        .setup(|app| {
            let window = WebviewWindowBuilder::new(app, "main", WebviewUrl::default())
                .title("mvot")
                .inner_size(1280.0, 900.0)
                .on_navigation(|url| {
                    let stay = belongs_to_mvot(url);
                    if !stay {
                        open_outside(url);
                    }
                    stay
                })
                .on_new_window(|url, _| {
                    open_outside(&url);
                    NewWindowResponse::Deny
                })
                .on_download(|_, _| true) // Without this, downloads are cancelled.
                .build()?;
            std::thread::spawn(move || follow(&window));
            Ok(())
        })
        .run(tauri::generate_context!())
        .expect("the window could not be opened");
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_mvot_stays_in_the_window_and_only_known_links_are_opened() {
        let cases = [
            ("http://localhost:47315/works", true, true),
            ("tauri://localhost/", true, false),
            ("http://localhost:3000/", false, true),
            ("http://localhost.evil.example:47315/", false, true),
            ("https://www.wisdomlib.org/", false, true),
            ("skim:///Users/me/a.pdf#page=3", false, true),
            ("obsidian://open?vault=Ekuro&file=PPP", false, true),
            ("obsidian://new?vault=Ekuro&content=x", false, false),
            ("file:///Applications/Calculator.app", false, false),
            ("ssh://evil.example", false, false),
        ];
        for (url, stays, opens) in cases {
            let url = url.parse().unwrap();
            assert_eq!(
                (belongs_to_mvot(&url), may_open(&url)),
                (stays, opens),
                "{url}"
            );
        }
    }
}
