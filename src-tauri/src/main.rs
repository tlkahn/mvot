//! The desktop window of mvot. It belongs to the checkout that it was built in.
//!
//! bin/desktop runs the servers. It stops them when its stdin closes, which the system does
//! when this process ends, however it ends.
// ponytail: only works with this checkout and its Ruby. Bundle them if mvot has to run on other Macs.

use std::io::{self, BufRead, BufReader};
use std::process::{Child, ChildStdin, Command, Stdio};
use std::sync::mpsc::channel;
use std::sync::{Arc, Condvar, Mutex};
use std::time::Duration;
use tauri::menu::{Menu, MenuItem};
use tauri::webview::{NewWindowResponse, PageLoadEvent, WebviewWindowBuilder};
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

fn start_servers() -> io::Result<Child> {
    Command::new(format!("{PROJECT}/bin/desktop"))
        .env("PORT", PORT.to_string())
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
}

/// What the window shows.
#[derive(Debug, PartialEq)]
enum Show {
    Splash,
    Page,
    Message(String),
}

/// The running bin/desktop. It stops when its stdin is dropped.
#[derive(Default)]
struct Servers {
    state: Mutex<State>,
    changed: Condvar,
}

#[derive(Default)]
struct State {
    stdin: Option<ChildStdin>,
    reload: bool,
}

impl Servers {
    /// Stops the servers. `follow` then starts them again, also if they had stopped with a message.
    fn reload(&self) {
        let mut state = self.state.lock().unwrap();
        state.reload = true;
        state.stdin = None;
        self.changed.notify_all();
    }

    fn reloading(&self) -> bool {
        self.state.lock().unwrap().reload
    }

    /// If a reload was asked for while they were starting, they stop again at once.
    fn started(&self, stdin: Option<ChildStdin>) {
        let mut state = self.state.lock().unwrap();
        state.stdin = stdin.filter(|_| !state.reload);
    }

    fn wait_for_reload(&self) {
        let state = self.state.lock().unwrap();
        let wait = self.changed.wait_while(state, |state| !state.reload);
        wait.unwrap().reload = false;
    }
}

/// Runs bin/desktop, and again after each reload. It says "ready", or the reason why it stopped.
fn follow(servers: &Servers, start: impl Fn() -> io::Result<Child>, show: impl Fn(Show)) {
    loop {
        let mut message = String::new();
        match start() {
            Ok(mut child) => {
                servers.started(child.stdin.take());
                for line in BufReader::new(child.stdout.take().unwrap())
                    .lines()
                    .map_while(Result::ok)
                {
                    if line != "ready" {
                        message += &format!("{line}\n");
                    } else if !servers.reloading() {
                        show(Show::Page);
                    }
                }
                let _ = child.wait();
                if message.is_empty() {
                    message = format!("The mvot server has stopped. Press Cmd+Shift+R to start it again.\nDetails: {PROJECT}/log/desktop.log");
                }
            }
            Err(error) => message = format!("{PROJECT}/bin/desktop cannot be started: {error}"),
        }
        if !servers.reloading() {
            show(Show::Message(message));
        }
        servers.wait_for_reload();
        show(Show::Splash);
    }
}

/// Keeps the address in the window for the next start, if it is a page of mvot.
fn remember(page: &mut Url, seen: Url) {
    if seen.scheme() == "http" && belongs_to_mvot(&seen) {
        *page = seen;
    }
}

fn main() {
    tauri::Builder::default()
        .setup(|app| {
            let (loaded, splash_loaded) = channel();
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
                .on_page_load(move |_, load| {
                    if load.event() == PageLoadEvent::Finished && load.url().scheme() == "tauri" {
                        let _ = loaded.send(());
                    }
                })
                .on_download(|_, _| true) // Without this, downloads are cancelled.
                .build()?;

            // Tauri's own menu, with one more item.
            let menu = Menu::default(app.handle())?;
            let submenus = menu.items()?;
            let view = submenus
                .iter()
                .filter_map(|item| item.as_submenu())
                .find(|submenu| submenu.text().is_ok_and(|text| text == "View"))
                .expect("the menu of Tauri has no View");
            let reload =
                MenuItem::with_id(app, "reload", "Reload mvot", true, Some("Cmd+Shift+R"))?;
            view.insert(&reload, 0)?;
            app.set_menu(menu)?;

            let servers = Arc::new(Servers::default());
            let page = Arc::new(Mutex::new(
                format!("http://localhost:{PORT}/").parse::<Url>()?,
            ));
            let (seen, last, running) = (window.clone(), page.clone(), servers.clone());
            app.on_menu_event(move |_, event| {
                if event.id() == "reload" {
                    if let Ok(url) = seen.url() {
                        remember(&mut last.lock().unwrap(), url);
                    }
                    running.reload();
                }
            });

            std::thread::spawn(move || {
                follow(&servers, start_servers, |what| {
                    let _ = match what {
                        // Without it, an address with a # might only scroll, and not load again.
                        Show::Splash => {
                            while splash_loaded.try_recv().is_ok() {}
                            let result = window.navigate("tauri://localhost/".parse().unwrap());
                            // A message that comes before it has loaded would be lost.
                            let _ = splash_loaded.recv_timeout(Duration::from_secs(5));
                            result
                        }
                        Show::Page => window.navigate(page.lock().unwrap().clone()),
                        Show::Message(text) => window.eval(format!(
                            "document.body.innerText = {}",
                            serde_json::json!(text)
                        )),
                    };
                })
            });
            Ok(())
        })
        .run(tauri::generate_context!())
        .expect("the window could not be opened");
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::mpsc::Receiver;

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

    /// `follow` with a small script in place of bin/desktop.
    struct Mvot {
        servers: Arc<Servers>,
        shown: Receiver<Show>,
        started: Arc<Mutex<Vec<u32>>>,
    }

    impl Mvot {
        fn start(script: &'static str) -> Self {
            Self::run(script, |_, _| {})
        }

        /// `starting` runs after each start of the script, before `follow` knows about it.
        fn run(script: &'static str, starting: impl Fn(&Servers, usize) + Send + 'static) -> Self {
            let servers = Arc::new(Servers::default());
            let started = Arc::new(Mutex::new(vec![]));
            let (send, shown) = channel();
            let (own, pids) = (servers.clone(), started.clone());
            std::thread::spawn(move || {
                let start = || {
                    assert_eq!(running(&pids.lock().unwrap()), [0; 0], "still running");
                    let child = Command::new("sh")
                        .args(["-c", script])
                        .stdin(Stdio::piped())
                        .stdout(Stdio::piped())
                        .spawn()?;
                    pids.lock().unwrap().push(child.id());
                    starting(&own, pids.lock().unwrap().len());
                    Ok(child)
                };
                follow(&own, start, |what| send.send(what).unwrap())
            });
            Mvot {
                servers,
                shown,
                started,
            }
        }

        fn next(&self) -> Show {
            self.shown
                .recv_timeout(Duration::from_secs(5))
                .expect("nothing more was shown")
        }

        fn shows_nothing_more(&self) -> bool {
            self.shown.recv_timeout(Duration::from_millis(300)).is_err()
        }
    }

    fn running(pids: &[u32]) -> Vec<u32> {
        let alive = |pid: &u32| {
            let kill = Command::new("kill")
                .args(["-0", &pid.to_string()])
                .stderr(Stdio::null())
                .status();
            kill.unwrap().success()
        };
        pids.iter().copied().filter(alive).collect()
    }

    #[test]
    fn a_reload_stops_the_servers_and_opens_the_page_again() {
        // Like bin/desktop, it needs a moment to stop, also after its output has ended.
        let mvot = Mvot::start("echo ready; cat >/dev/null; exec >&-; sleep 0.2");
        assert_eq!(mvot.next(), Show::Page);
        for _ in 0..2 {
            mvot.servers.reload();
            assert_eq!([mvot.next(), mvot.next()], [Show::Splash, Show::Page]);
        }
        assert!(mvot.shows_nothing_more());
        let started = mvot.started.lock().unwrap();
        assert_eq!(running(&started), started[2..]);
    }

    #[test]
    fn a_reload_starts_mvot_again_after_a_message() {
        let mvot = Mvot::start("echo Some gems are missing.; exit 1");
        let message = || Show::Message("Some gems are missing.\n".into());
        assert_eq!(mvot.next(), message());
        assert!(mvot.shows_nothing_more());
        mvot.servers.reload();
        assert_eq!([mvot.next(), mvot.next()], [Show::Splash, message()]);
        assert!(mvot.shows_nothing_more());
    }

    #[test]
    fn if_the_servers_cannot_be_started_the_window_says_so_once_and_waits() {
        let servers = Arc::new(Servers::default());
        let (send, shown) = channel();
        let own = servers.clone();
        std::thread::spawn(move || {
            let start = || Err(io::Error::from(io::ErrorKind::PermissionDenied));
            follow(&own, start, |what| send.send(what).unwrap())
        });
        let next = || shown.recv_timeout(Duration::from_secs(5)).unwrap();
        let nothing_more = || shown.recv_timeout(Duration::from_millis(300)).is_err();
        let says_so = |what| matches!(what, Show::Message(text) if text.contains("cannot be started: permission denied"));
        assert!(says_so(next()));
        assert!(nothing_more());
        servers.reload();
        assert_eq!(next(), Show::Splash);
        assert!(says_so(next()));
        assert!(nothing_more());
    }

    #[test]
    fn a_reload_while_the_servers_are_starting_is_not_lost() {
        let mvot = Mvot::run("echo ready; cat >/dev/null", |servers, start| {
            if start == 1 {
                servers.reload()
            }
        });
        assert_eq!([mvot.next(), mvot.next()], [Show::Splash, Show::Page]);
        assert!(mvot.shows_nothing_more());
        let started = mvot.started.lock().unwrap();
        assert_eq!(running(&started), started[1..]);
    }

    #[test]
    fn only_a_page_of_mvot_is_opened_again() {
        let mut page: Url = "http://localhost:47315/".parse().unwrap();
        let verse = "http://localhost:47315/works/2#VBT%201.2";
        for (seen, kept) in [
            ("tauri://localhost/", "http://localhost:47315/"),
            (verse, verse),
            ("tauri://localhost/", verse),
            ("about:blank", verse),
        ] {
            remember(&mut page, seen.parse().unwrap());
            assert_eq!(page.as_str(), kept, "{seen}");
        }
    }
}
