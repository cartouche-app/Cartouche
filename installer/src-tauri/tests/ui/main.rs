//! The installer's window itself, built as it ships (the frontend of
//! ../dist, in the system's webview), clicked through as a person does,
//! against the fakes: in English, French, Spanish and German, the texts
//! read from the window's own translations.
//!
//!     npm run build    # in installer/
//!     cargo test --features ui-tests --test ui [scenario]
//!
//! Each scenario runs in a process of its own (a webview's event loop
//! starts once per process), the window on the screen: on Linux, under
//! xvfb-run. See ../README.md.

use std::{
    io::Write,
    panic::AssertUnwindSafe,
    process::{Command, ExitCode},
    sync::mpsc,
    time::{Duration, Instant},
};

use cartouche_installer_fakes::{
    AccountConfig, FakeAnisette, FakeApple, FakeGithub, FakeIphone, FakeUsbmuxd, IphoneConfig, Trust,
    apple::Failure,
    github::{BUNDLE_ID, UPDATE_KEY},
    ipa::CartoucheIpa,
};
use cartouche_installer_lib::{
    Environment, SILENCE, http_client,
    update_signature::{self, Settings},
};
use idevice::usbmuxd::UsbmuxdAddr;
use serde_json::{Value, json};
use tauri::{AppHandle, Listener, Manager, Wry};

mod cables;
mod certificates;
mod keyboard;
mod licences;
mod page;

const EMAIL: &str = "camille.testeur@example.com";
const PASSWORD: &str = "Correct-Horse-7";
const PAIRING_FILE: &str = "Documents/SideStore/Documents/ALTPairingFile.mobiledevicepairing";
/// How long a scenario may take, start to end, before it counts as failed.
const SCENARIO_TIMEOUT: Duration = Duration::from_secs(300);

struct Scenario {
    name: &'static str,
    language: &'static str,
    /// What the fakes are before the window opens.
    prepare: fn(&Fakes),
    run: fn(&Ui, &Fakes),
    /// Whether the window's file dialogs answer with the files the
    /// scenario chose (`ui.choose_files`): no test can click through the
    /// system's.
    file_dialogs: bool,
}

const SCENARIOS: &[Scenario] = &[
    Scenario { name: "first_install_en", language: "en", prepare: publish, run: first_install, file_dialogs: false },
    Scenario { name: "first_install_fr", language: "fr", prepare: publish, run: first_install, file_dialogs: false },
    Scenario { name: "first_install_es", language: "es", prepare: publish, run: first_install, file_dialogs: false },
    Scenario { name: "first_install_de", language: "de", prepare: publish, run: first_install, file_dialogs: false },
    Scenario {
        name: "everything_goes_wrong_fr",
        language: "fr",
        prepare: github_down,
        run: everything_goes_wrong,
        file_dialogs: false,
    },
    Scenario { name: "without_a_keychain_en", language: "en", prepare: no_keychain, run: without_a_keychain, file_dialogs: false },
    Scenario { name: "own_certificate_fr", language: "fr", prepare: publish, run: own_certificate, file_dialogs: true },
    Scenario { name: "max_devices_fr", language: "fr", prepare: publish, run: max_devices, file_dialogs: false },
    Scenario { name: "machine_refused_fr", language: "fr", prepare: publish, run: machine_refused, file_dialogs: false },
    Scenario { name: "late_events_en", language: "en", prepare: publish, run: late_events, file_dialogs: false },
    Scenario { name: "newer_installer_en", language: "en", prepare: newer_out, run: newer_installer, file_dialogs: false },
    Scenario { name: "newer_installer_fr", language: "fr", prepare: newer_out, run: newer_installer, file_dialogs: false },
    Scenario { name: "newer_installer_es", language: "es", prepare: newer_out, run: newer_installer, file_dialogs: false },
    Scenario { name: "newer_installer_de", language: "de", prepare: newer_out, run: newer_installer, file_dialogs: false },
    Scenario { name: "no_code_fr", language: "fr", prepare: code_never_typed, run: no_code, file_dialogs: false },
    Scenario { name: "cables_fr", language: "fr", prepare: publish, run: cables::plugged_and_unplugged, file_dialogs: false },
    Scenario { name: "certificates_fr", language: "fr", prepare: publish, run: certificates::asked_before_a_revocation, file_dialogs: false },
    Scenario { name: "keyboard_fr", language: "fr", prepare: github_down, run: keyboard::without_a_mouse, file_dialogs: false },
    Scenario { name: "licences_fr", language: "fr", prepare: publish, run: licences::read, file_dialogs: false },
];

/// The version every scenario installs.
const VERSION: &str = "0.12.0";

fn publish(f: &Fakes) {
    f.github.publish(VERSION, CartoucheIpa::new(VERSION).build());
}

/// The version of the Installer after this one.
fn next_installer() -> String {
    let patch: u64 = env!("CARGO_PKG_VERSION_PATCH").parse().expect("a number");
    format!("{}.{}.{}", env!("CARGO_PKG_VERSION_MAJOR"), env!("CARGO_PKG_VERSION_MINOR"), patch + 1)
}

fn newer_out(f: &Fakes) {
    publish(f);
    f.github.publish_installer(&next_installer());
}

fn github_down(f: &Fakes) {
    newer_out(f);
    f.github.state().source_status = Some(503);
    f.github.state().api_status = Some(503);
    f.usbmuxd.unplug(&f.iphone);
    // The window's first list of the iPhones is still on its way when the
    // iPhone is plugged in and Refresh clicked.
    f.usbmuxd.hold_lists();
}

fn code_never_typed(f: &Fakes) {
    publish(f);
    // Not the five minutes a person has.
    f.code_wait.set(Some(Duration::from_secs(5)));
}

fn no_keychain(f: &Fakes) {
    publish(f);
    f.keychain.break_service(&f.keyring_service);
}

fn main() -> ExitCode {
    if let Ok(name) = std::env::var("CARTOUCHE_UI_SCENARIO") {
        let scenario = SCENARIOS
            .iter()
            .find(|s| s.name == name)
            .unwrap_or_else(|| panic!("no scenario {name}"));
        run_in_window(scenario);
    }
    let filter: Option<String> = std::env::args().skip(1).find(|a| !a.starts_with('-'));
    let mut failed = Vec::new();
    let mut ran = 0;
    for Scenario { name, .. } in SCENARIOS {
        if filter.as_deref().is_some_and(|f| !name.contains(f)) {
            continue;
        }
        ran += 1;
        println!("ui scenario {name} …");
        let started = Instant::now();
        let ok = run_child(name);
        println!(
            "ui scenario {name}: {} in {:.1} s",
            if ok { "ok" } else { "FAILED" },
            started.elapsed().as_secs_f64()
        );
        if !ok {
            failed.push(*name);
        }
    }
    println!("\nui scenarios: {} ran, {} failed {failed:?}", ran, failed.len());
    if failed.is_empty() { ExitCode::SUCCESS } else { ExitCode::FAILURE }
}

fn run_child(name: &str) -> bool {
    let mut command = Command::new(std::env::current_exe().expect("this test"));
    command.env("CARTOUCHE_UI_SCENARIO", name);
    if cfg!(target_os = "linux") {
        // WebKitGTK under Xvfb, without a GPU.
        command.env("WEBKIT_DISABLE_COMPOSITING_MODE", "1");
        command.env("WEBKIT_DISABLE_DMABUF_RENDERER", "1");
    }
    let mut child = command.spawn().expect("start the scenario");
    let started = Instant::now();
    loop {
        if let Some(status) = child.try_wait().expect("scenario status") {
            if !status.success() {
                eprintln!("ui scenario {name}: ended with {status}");
            }
            return status.success();
        }
        if started.elapsed() > SCENARIO_TIMEOUT {
            let _ = child.kill();
            eprintln!("ui scenario {name}: no end after {SCENARIO_TIMEOUT:?}");
            return false;
        }
        std::thread::sleep(Duration::from_millis(100));
    }
}

/// The fakes around the window, as in the other tests.
struct Fakes {
    iphone: FakeIphone,
    usbmuxd: FakeUsbmuxd,
    apple: FakeApple,
    github: FakeGithub,
    keychain: cartouche_installer_fakes::MemoryKeychain,
    keyring_service: String,
    code: String,
    team_id: String,
    /// How long a sign-in waits for its code, when not as long as the app's.
    code_wait: std::cell::Cell<Option<Duration>>,
}

impl Fakes {
    fn installed(&self) -> Option<String> {
        self.iphone.app(BUNDLE_ID).and_then(|app| {
            app.info.get("CFBundleShortVersionString").and_then(|v| v.as_string()).map(str::to_string)
        })
    }
}

/// The window, as a test drives it: JavaScript sent with eval, its answer
/// back by a command of the tests' own plugin (`reports`).
struct Ui {
    handle: AppHandle<Wry>,
    answers: mpsc::Receiver<Value>,
    next: std::cell::Cell<u64>,
    texts: Value,
    /// The scenario's name, which its captures start with.
    scenario: &'static str,
}

/// What every step's script can use: waiting for a text, clicking a button
/// by its label, typing into a field as React expects.
const DRIVER: &str = r#"
if (!window.__ui) window.__ui = {
  sleep(ms) { return new Promise((r) => setTimeout(r, ms)); },
  text() { return document.body ? document.body.textContent.replace(/\s+/g, " ") : ""; },
  // French puts a no-break space before ":": every space counts as one.
  has(t) { return __ui.text().includes(t.replace(/\s+/g, " ")); },
  async waitFor(fn, what, timeout) {
    const start = Date.now();
    for (;;) {
      let v = null;
      try { v = fn(); } catch (e) {}
      if (v) return v;
      if (Date.now() - start > (timeout || 30000))
        throw new Error("waited for " + what + " in: " + __ui.text().slice(0, 4000));
      await __ui.sleep(50);
    }
  },
  clickables() { return [...document.querySelectorAll("button, [role=button]")]; },
  find(label) {
    const all = __ui.clickables();
    return all.find((b) => b.textContent.trim() === label) || all.find((b) => b.textContent.includes(label));
  },
  async click(label) {
    const b = await __ui.waitFor(() => { const b = __ui.find(label); return b && !b.disabled ? b : null; },
      "an enabled button " + JSON.stringify(label));
    b.click();
    return true;
  },
  async type(placeholder, value) {
    const input = await __ui.waitFor(() => [...document.querySelectorAll("input")].find((i) =>
      placeholder === "password" ? i.type === "password" : i.placeholder === placeholder), "the field " + placeholder);
    Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value").set.call(input, value);
    input.dispatchEvent(new Event("input", { bubbles: true }));
    return true;
  },
  closeModal() {
    const z = (c) => Number(getComputedStyle(c).zIndex) || 0;
    const top = [...document.querySelectorAll(".modal-container")].sort((a, b) => z(a) - z(b)).pop();
    const close = top && top.querySelector(".modal-close");
    if (!close) throw new Error("no dialog to close");
    close.click();
    return true;
  },
  value(placeholder) {
    const input = [...document.querySelectorAll("input")].find((i) => i.placeholder === placeholder);
    return input ? input.value : null;
  },
  // From here on, the events whose name starts with PREFIX reach their
  // listener in the window MS late, or never if it is gone by then: as on
  // a Mac, whose main thread hands the window each event while a command's
  // answer comes another way. Tauri runs a listener through runCallback,
  // which finds it in the window's map of callbacks, and drops the event
  // once the listener is gone (scripts/core.js of the pinned Tauri).
  delayEvents(prefix, ms) {
    const callbacks = window.__TAURI_INTERNALS__.callbacks;
    if (!(callbacks instanceof Map)) throw new Error("no map of Tauri's callbacks to delay the events in");
    const get = Map.prototype.get;
    const late = (__ui.late = { delivered: 0, dropped: 0 });
    Object.defineProperty(callbacks, "get", {
      configurable: true,
      value(id) {
        const callback = get.call(callbacks, id);
        if (!callback) return callback;
        return (data) => {
          if (!data || typeof data.event !== "string" || !data.event.startsWith(prefix)) return callback(data);
          setTimeout(() => {
            const listener = get.call(callbacks, id);
            if (listener) {
              late.delivered++;
              listener(data);
            } else {
              late.dropped++;
            }
          }, ms);
        };
      },
    });
    return true;
  },
  // A command, never an event: Tauri can set an event aside for good
  // (src/questions.rs).
  report(id, result) {
    return window.__TAURI_INTERNALS__.invoke("plugin:ui-test|report", { answer: Object.assign({ id }, result) });
  },
  async run(id, step) {
    try {
      const value = await step();
      await __ui.report(id, { ok: true, value: value === undefined ? null : value });
    } catch (e) {
      await __ui.report(id, { ok: false, error: String((e && e.message) || e) });
    }
  },
};
"#;

impl Ui {
    /// Runs `body`, an async function's body, in the window: its value, or
    /// the error it threw.
    fn run(&self, body: &str, timeout: Duration) -> Result<Value, String> {
        let id = self.next.get();
        self.next.set(id + 1);
        let window = self.handle.get_webview_window("main").expect("the window");
        window
            .eval(format!("{DRIVER}\n__ui.run({id}, async () => {{ {body} }});"))
            .expect("eval");
        let deadline = Instant::now() + timeout;
        loop {
            let left = deadline.saturating_duration_since(Instant::now());
            match self.answers.recv_timeout(left) {
                Ok(answer) if answer["id"] == id => {
                    return if answer["ok"] == true {
                        Ok(answer["value"].clone())
                    } else {
                        Err(answer["error"].as_str().unwrap_or("").to_string())
                    };
                }
                Ok(_) => continue,
                Err(_) => return Err(format!("no answer from the window in {timeout:?} to: {body}")),
            }
        }
    }

    fn step(&self, body: &str) -> Value {
        self.run(body, Duration::from_secs(60)).unwrap_or_else(|e| panic!("{e}"))
    }

    /// Waits until the window is there and its page answers.
    fn wait_ready(&self) {
        let start = Instant::now();
        loop {
            if self.handle.get_webview_window("main").is_some()
                && self.run("return !!document.querySelector('.workspace');", Duration::from_millis(1500)) == Ok(json!(true))
            {
                return;
            }
            assert!(start.elapsed() < Duration::from_secs(60), "the window did not open");
            std::thread::sleep(Duration::from_millis(200));
        }
    }

    fn wait_text(&self, text: &str) {
        self.step(&format!(
            "await __ui.waitFor(() => __ui.has({0}), {0});",
            js(text)
        ));
    }

    fn has_text(&self, text: &str) -> bool {
        self.step(&format!("return __ui.has({});", js(text))) == json!(true)
    }

    fn click(&self, label: &str) {
        self.step(&format!("return await __ui.click({});", js(label)));
    }

    /// What the button named `label` copies: the page's clipboard gives it
    /// to the test, and the computer's own keeps what it held.
    fn copied(&self, label: &str) -> String {
        let copied = self.step(&format!(
            "let copied = null;
            const clipboard = {{ writeText: async (text) => {{ copied = text; }} }};
            Object.defineProperty(navigator, 'clipboard', {{ configurable: true, value: clipboard }});
            try {{ await __ui.click({}); }} finally {{ delete navigator.clipboard; }}
            return copied;",
            js(label)
        ));
        copied.as_str().unwrap_or_else(|| panic!("{label} copied nothing")).to_string()
    }

    fn type_into(&self, placeholder: &str, value: &str) {
        self.step(&format!("return await __ui.type({}, {});", js(placeholder), js(value)));
    }

    /// Waits until `count` dialogs are open, no more and no fewer.
    fn wait_dialogs(&self, count: usize) {
        self.step(&format!(
            "await __ui.waitFor(() => document.querySelectorAll('.modal').length === {count}, '{count} open dialogs');"
        ));
    }

    fn close_dialog(&self) {
        self.step("return __ui.closeModal();");
    }

    /// From now on, the window gets each event whose name starts with
    /// `prefix` `delay` late, or never if it has stopped listening to it by
    /// then, as Tauri drops an event whose listener is gone.
    fn delay_events(&self, prefix: &str, delay: Duration) {
        self.step(&format!("return __ui.delayEvents({}, {});", js(prefix), delay.as_millis()));
    }

    /// Of the events [`Ui::delay_events`] held back, how many reached their
    /// listener, and how many came once the window had stopped listening.
    fn late_events(&self) -> (u64, u64) {
        let late = self.step("return __ui.late;");
        (late["delivered"].as_u64().expect("delivered"), late["dropped"].as_u64().expect("dropped"))
    }

    /// The titles of the dialog's steps that show `icon`, a class of
    /// OperationView's: `operation-check` (done), `operation-error`
    /// (failed), `operation-skipped`, `loading-icon` or `waiting-icon`.
    fn steps_showing(&self, icon: &str) -> Vec<String> {
        let titles = self.step(&format!(
            "return [...document.querySelectorAll('.operation-step')]
              .filter((step) => step.querySelector('.operation-step-icon .' + {}))
              .map((step) => step.querySelector('.operation-step-internal p').textContent);",
            js(icon)
        ));
        serde_json::from_value(titles).expect("titles")
    }

    /// What the next file dialogs answer, in order, as if the person
    /// picked these files.
    fn choose_files(&self, paths: &[&std::path::Path]) {
        let choices = self.handle.state::<FileChoices>();
        choices.0.lock().unwrap().extend(paths.iter().map(|path| path.to_string_lossy().to_string()));
    }

    /// Waits until the window gave the person's browser an address, and
    /// gives those it did, in order.
    fn opened(&self) -> Vec<String> {
        let start = Instant::now();
        loop {
            let opened = self.handle.state::<Opened>().0.lock().unwrap().clone();
            if !opened.is_empty() {
                return opened;
            }
            assert!(start.elapsed() < Duration::from_secs(30), "the window opened no address");
            std::thread::sleep(Duration::from_millis(50));
        }
    }

    /// The text of `key` in the window's language.
    fn t(&self, key: &str) -> String {
        self.t_with(key, &[])
    }

    fn t_with(&self, key: &str, values: &[(&str, &str)]) -> String {
        let mut text = key
            .split('.')
            .fold(&self.texts, |v, part| &v[part])
            .as_str()
            .unwrap_or_else(|| panic!("no text {key}"))
            .to_string();
        for (name, value) in values {
            text = text.replace(&format!("{{{{{name}}}}}"), value);
        }
        text
    }

    /// The first suggestion for an error, up to its first link.
    fn suggestion(&self, kind: &str) -> String {
        let first = self.texts["error"]["suggestions"][kind][0].as_str().unwrap_or_else(|| panic!("no suggestion {kind}"));
        first.split("((").next().unwrap().trim().to_string()
    }

    /// No key shows instead of its text: every text the window shows is
    /// in its language's file.
    fn no_raw_keys(&self) {
        // innerText, which keeps the blocks apart: "…an app." then "Settings"
        // is not a key.
        let found = self.step(
            r#"return document.body.innerText.match(/\b(common|dropdown|app|steps|install|apple_id|signing|device|operations?|certificates|app_ids|settings|licences|dialog|error)\.[a-z_]+(\.[a-z_]+)*\b/gi);"#,
        );
        assert_eq!(found, Value::Null, "keys shown instead of texts");
    }

    /// A picture of the window as a person sees it, `selector` scrolled to
    /// just under the window's header: `<scenario>-<name>.png`, in the
    /// folder CARTOUCHE_UI_CAPTURES names. installer.yml keeps them with
    /// the run, so that a change to the window is seen on a Mac and on
    /// Windows before it merges. Without that folder, nothing. A picture
    /// the system will not take is said, never a failure: the scenario
    /// tests the installer, not the computer's screen.
    fn capture(&self, name: &str, selector: &str) {
        let Some(dir) = std::env::var_os("CARTOUCHE_UI_CAPTURES").map(std::path::PathBuf::from) else {
            return;
        };
        std::fs::create_dir_all(&dir).expect("captures folder");
        // Still: no toast passing over it, no caret blinking in a field.
        self.step(&format!(
            r#"document.activeElement?.blur();
            const element = document.querySelector({0});
            if (!element) throw new Error("nothing to capture at " + {0});
            const header = document.querySelector(".workspace-header");
            window.scrollTo(0, element.getBoundingClientRect().top + window.scrollY - (header ? header.offsetHeight : 0) - 16);
            if (!document.getElementById("ui-capture")) {{
              const style = document.createElement("style");
              style.id = "ui-capture";
              style.textContent = "[data-sonner-toaster] {{ display: none !important; }}";
              document.head.appendChild(style);
            }}
            await __ui.sleep(500);
            return true;"#,
            js(selector)
        ));
        let path = dir.join(format!("{}-{name}.png", self.scenario));
        let captured = capture_window(&self.handle, &path).and_then(|()| match std::fs::metadata(&path) {
            Ok(file) if file.len() > 0 => Ok(()),
            _ => Err("no picture written".to_string()),
        });
        match captured {
            Ok(()) => println!("captured {}", path.display()),
            Err(error) => eprintln!("no capture of the window in {}: {error}", path.display()),
        }
        self.step(r#"document.getElementById("ui-capture")?.remove(); window.scrollTo(0, 0); return true;"#);
    }
}

/// Runs `command`, stopped if it has not ended in `limit`: a system that
/// asks a person for leave to record the screen would wait for good.
fn run_for(command: &mut Command, limit: Duration) -> Result<(), String> {
    let mut child = command.spawn().map_err(|e| format!("{command:?}: {e}"))?;
    let started = Instant::now();
    loop {
        if let Some(status) = child.try_wait().map_err(|e| e.to_string())? {
            return if status.success() { Ok(()) } else { Err(format!("{command:?}: {status}")) };
        }
        if started.elapsed() > limit {
            let _ = child.kill();
            return Err(format!("{command:?}: no end after {limit:?}"));
        }
        std::thread::sleep(Duration::from_millis(100));
    }
}

/// The window as the system draws it, its frame and title bar included,
/// in `path`, a PNG. On a Mac, screencapture, by the window's number, which
/// needs leave to record the screen (GitHub's Macs give it).
#[cfg(target_os = "macos")]
fn capture_window(handle: &AppHandle<Wry>, path: &std::path::Path) -> Result<(), String> {
    let window = handle.get_webview_window("main").ok_or("no window")?;
    let (tx, rx) = mpsc::channel();
    handle
        .run_on_main_thread(move || {
            // SAFETY: an NSWindow, on the main thread, as AppKit wants.
            let number = window.ns_window().map(|ns_window| unsafe { window_number(ns_window) });
            let _ = tx.send(number.map_err(|e| e.to_string()));
        })
        .map_err(|e| e.to_string())?;
    let number = rx.recv_timeout(Duration::from_secs(10)).map_err(|e| e.to_string())??;
    run_for(
        Command::new("screencapture").args(["-x", "-o", &format!("-l{number}")]).arg(path),
        Duration::from_secs(30),
    )
}

/// -[NSWindow windowNumber]: the window server's number for the window.
#[cfg(target_os = "macos")]
unsafe fn window_number(ns_window: *mut std::ffi::c_void) -> isize {
    use std::ffi::{c_char, c_void};
    #[link(name = "objc", kind = "dylib")]
    unsafe extern "C" {
        fn sel_registerName(name: *const c_char) -> *const c_void;
        fn objc_msgSend();
    }
    // objc_msgSend called as the method is declared: no argument, an NSInteger back.
    let send: unsafe extern "C" fn(*mut c_void, *const c_void) -> isize =
        unsafe { std::mem::transmute(objc_msgSend as unsafe extern "C" fn()) };
    unsafe { send(ns_window, sel_registerName(c"windowNumber".as_ptr())) }
}

/// On Windows, PrintWindow, which draws the window even where another
/// covers it, the webview's content included, cut to what is drawn of the
/// window: [`WINDOWS_CAPTURE`].
#[cfg(windows)]
fn capture_window(handle: &AppHandle<Wry>, path: &std::path::Path) -> Result<(), String> {
    let window = handle.get_webview_window("main").ok_or("no window")?;
    let hwnd = window.hwnd().map_err(|e| e.to_string())?.0 as isize;
    let script = std::env::temp_dir().join(format!("cartouche-installer-capture-{}.ps1", std::process::id()));
    std::fs::write(&script, WINDOWS_CAPTURE).map_err(|e| e.to_string())?;
    let captured = run_for(
        Command::new("powershell")
            .args(["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File"])
            .arg(&script)
            .arg(hwnd.to_string())
            .arg(path),
        Duration::from_secs(60),
    );
    let _ = std::fs::remove_file(&script);
    captured
}

/// The window `$Hwnd` in `$Out`, a PNG, as Windows draws it: PrintWindow
/// with PW_RENDERFULLCONTENT, for the webview, which DirectComposition
/// draws, then cut to the window's frame without the invisible borders
/// Windows puts around it for resizing (DWMWA_EXTENDED_FRAME_BOUNDS).
#[cfg(windows)]
const WINDOWS_CAPTURE: &str = r#"param([long] $Hwnd, [string] $Out)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class InstallerWindow {
    [StructLayout(LayoutKind.Sequential)]
    public struct Rect { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr window, out Rect rect);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr window, IntPtr dc, uint flags);
    [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr window, int attribute, out Rect rect, int size);
}
'@
[void][InstallerWindow]::SetProcessDPIAware()
$window = [IntPtr]::new($Hwnd)
$outer = New-Object InstallerWindow+Rect
if (-not [InstallerWindow]::GetWindowRect($window, [ref]$outer)) { throw 'no such window' }
$drawn = New-Object InstallerWindow+Rect
if ([InstallerWindow]::DwmGetWindowAttribute($window, 9, [ref]$drawn, 16) -ne 0) { $drawn = $outer }
$bitmap = [System.Drawing.Bitmap]::new($outer.Right - $outer.Left, $outer.Bottom - $outer.Top)
$graphics = [System.Drawing.Graphics]::FromImage($bitmap)
$dc = $graphics.GetHdc()
$printed = [InstallerWindow]::PrintWindow($window, $dc, 2)
$graphics.ReleaseHdc($dc)
if (-not $printed) { throw 'PrintWindow failed' }
$area = [System.Drawing.Rectangle]::new($drawn.Left - $outer.Left, $drawn.Top - $outer.Top, $drawn.Right - $drawn.Left, $drawn.Bottom - $drawn.Top)
$bitmap.Clone($area, $bitmap.PixelFormat).Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
"#;

/// On Linux, the X server's screen (Xvfb's, for the tests) cut to the
/// window, by ImageMagick's import: its content, as Xvfb has no window
/// manager to draw a frame.
#[cfg(target_os = "linux")]
fn capture_window(handle: &AppHandle<Wry>, path: &std::path::Path) -> Result<(), String> {
    let window = handle.get_webview_window("main").ok_or("no window")?;
    let position = window.inner_position().map_err(|e| e.to_string())?;
    let size = window.inner_size().map_err(|e| e.to_string())?;
    let area = format!("{}x{}+{}+{}", size.width, size.height, position.x.max(0), position.y.max(0));
    run_for(
        Command::new("import").args(["-window", "root", "-crop", &area, "+repage"]).arg(path),
        Duration::from_secs(30),
    )
}

#[cfg(not(any(target_os = "macos", windows, target_os = "linux")))]
fn capture_window(_: &AppHandle<Wry>, _: &std::path::Path) -> Result<(), String> {
    Err("no captures on this system".to_string())
}

/// LANGUAGE's texts as the window has them (src/catalog.ts): from the
/// window's String Catalog, src/Installer.xcstrings, by the parts of their
/// keys, "steps.iphone_title" under "steps", a part that is a number a place
/// in a list, as an error's suggestions are.
fn texts_of(language: &str) -> Value {
    let catalog: Value = serde_json::from_str(
        &std::fs::read_to_string(std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../src/Installer.xcstrings"))
            .expect("translations"),
    )
    .expect("translations");
    let mut root = serde_json::Map::new();
    for (key, entry) in catalog["strings"].as_object().expect("strings") {
        let Some(text) = entry["localizations"][language]["stringUnit"]["value"].as_str() else { continue };
        let parts: Vec<&str> = key.split('.').collect();
        let mut node = &mut root;
        for part in &parts[..parts.len() - 1] {
            node = node
                .entry(part.to_string())
                .or_insert_with(|| Value::Object(serde_json::Map::new()))
                .as_object_mut()
                .expect("a text where a group is");
        }
        node.insert(parts[parts.len() - 1].to_string(), Value::String(text.to_string()));
    }
    listed(Value::Object(root))
}

/// A group whose parts are 0, 1, 2… is a list, in that order.
fn listed(value: Value) -> Value {
    let Value::Object(map) = value else { return value };
    let mut map: Vec<(String, Value)> = map.into_iter().map(|(part, value)| (part, listed(value))).collect();
    let numbered = |map: &[(String, Value)]| -> Option<Vec<usize>> {
        map.iter().map(|(part, _)| part.parse::<usize>().ok().filter(|n| n.to_string() == *part)).collect()
    };
    match numbered(&map) {
        Some(mut places) if !places.is_empty() => {
            places.sort_unstable();
            if places.iter().enumerate().all(|(at, place)| at == *place) {
                map.sort_by_key(|(part, _)| part.parse::<usize>().unwrap_or(usize::MAX));
                return Value::Array(map.into_iter().map(|(_, value)| value).collect());
            }
            Value::Object(map.into_iter().collect())
        }
        _ => Value::Object(map.into_iter().collect()),
    }
}

fn js(text: &str) -> String {
    serde_json::to_string(text).expect("JSON")
}

/// Where the window's answers to the steps go.
struct Reports(mpsc::Sender<Value>);

/// A step's answer, from the window.
#[tauri::command]
fn report(reports: tauri::State<'_, Reports>, answer: Value) {
    let _ = reports.0.send(answer);
}

/// The tests' own plugin, which the window's steps answer through: a
/// command, never an event, which Tauri sets aside when another thread
/// holds its event listeners at that instant, until a later event that has
/// a listener in Rust (src/questions.rs). Its one command is in no
/// capability: `run_in_window` allows it.
fn reports(answers: mpsc::Sender<Value>) -> tauri::plugin::TauriPlugin<Wry> {
    tauri::plugin::Builder::new("ui-test")
        .invoke_handler(tauri::generate_handler![report])
        .setup(move |app, _| {
            app.manage(Reports(answers));
            Ok(())
        })
        .build()
}

/// Keeps Tauri's event listeners busy for the whole scenario, from another
/// thread that listens and unlistens without a pause: as at any instant the
/// installer may (it sends an event for each line of its log). What the
/// window sends to Rust must get through anyway, which an event would not
/// (src/questions.rs).
fn keep_event_listeners_busy(handle: AppHandle<Wry>) {
    std::thread::spawn(move || {
        loop {
            let id = handle.listen_any("busy", |_| {});
            handle.unlisten(id);
            std::thread::yield_now();
        }
    });
}

/// The files the next file dialogs answer with.
#[derive(Default)]
struct FileChoices(std::sync::Mutex<std::collections::VecDeque<String>>);

/// A file dialog that answers the next file chosen, or that the person
/// cancelled when there is none.
#[tauri::command]
fn open(choices: tauri::State<'_, FileChoices>) -> Option<String> {
    choices.0.lock().unwrap().pop_front()
}

/// The dialog plugin, by its name, in the real one's place: the window
/// calls it as it ships, and gets the files the scenario chose.
fn file_dialogs() -> tauri::plugin::TauriPlugin<Wry> {
    tauri::plugin::Builder::new("dialog")
        .invoke_handler(tauri::generate_handler![open])
        .setup(|app, _| {
            app.manage(FileChoices::default());
            Ok(())
        })
        .build()
}

/// The addresses the window gave the person's browser.
#[derive(Default)]
struct Opened(std::sync::Mutex<Vec<String>>);

/// A browser that only takes note of the address.
#[tauri::command]
fn open_url(opened: tauri::State<'_, Opened>, url: String) {
    opened.0.lock().unwrap().push(url);
}

/// The opener plugin, by its name, in the real one's place: no scenario
/// opens this computer's own browser.
fn browser() -> tauri::plugin::TauriPlugin<Wry> {
    tauri::plugin::Builder::new("opener")
        .invoke_handler(tauri::generate_handler![open_url])
        .setup(|app, _| {
            app.manage(Opened::default());
            Ok(())
        })
        .build()
}

fn run_in_window(scenario: &Scenario) -> ! {
    let Scenario { name, language, .. } = scenario;
    let keychain = cartouche_installer_fakes::keychain::install();
    let keyring_service = format!("cartouche-installer-uitest-{name}");
    let (usbmuxd, apple, anisette, github) = tauri::async_runtime::block_on(async {
        (
            FakeUsbmuxd::start().await.expect("fake usbmuxd"),
            FakeApple::start().await,
            FakeAnisette::start().await,
            FakeGithub::start().await,
        )
    });
    let iphone = FakeIphone::new(IphoneConfig::iphone_17_pro(1));
    usbmuxd.plug(&iphone);
    let account = AccountConfig::new(EMAIL, PASSWORD);
    let code = account.code.clone();
    let team_id = apple.add_account(account);
    let http = reqwest::Client::builder()
        .proxy(reqwest::Proxy::all(github.proxy_url()).expect("proxy"))
        .tls_certs_only([reqwest::Certificate::from_der(&github.ca_der()).expect("certificate")]);
    let http = http_client(http, SILENCE).expect("HTTP client");
    // The key the fake GitHub signs Cartouche's releases with, under the
    // rule this build was made with.
    let mut environment = Environment::new(
        UsbmuxdAddr::TcpSocket(usbmuxd.addr()),
        http,
        Some(apple.proxy_url()),
        vec![anisette.url()],
        keyring_service.clone(),
        Settings { keys: vec![UPDATE_KEY.to_string()], rule: update_signature::settings().rule },
    );

    let fakes = Fakes {
        iphone,
        usbmuxd,
        apple,
        github,
        keychain,
        keyring_service: keyring_service.clone(),
        code,
        team_id,
        code_wait: Default::default(),
    };
    (scenario.prepare)(&fakes);
    if let Some(wait) = fakes.code_wait.get() {
        environment.code_wait = wait;
    }

    let mut context = cartouche_installer_lib::context();
    // A data folder of its own, never the installer's.
    context.config_mut().identifier = format!("io.github.clabeuhtegrite.cartouche.installer.uitests.{name}");
    // The tests' plugin is in no capability of the window: its one command,
    // allowed here (Tauri's own way, unstable, which the tests' pinned
    // version of Tauri keeps).
    context
        .runtime_authority_mut()
        .__allow_command("plugin:ui-test|report".into(), tauri::utils::acl::ExecutionContext::Local);
    let (tx, answers) = mpsc::channel();
    let mut builder = cartouche_installer_lib::configure(tauri::Builder::default(), environment)
        .plugin(reports(tx))
        .plugin(browser());
    if scenario.file_dialogs {
        builder = builder.plugin(file_dialogs());
    }
    let app = builder.build(context).expect("installer");
    let data_dir = app.path().app_data_dir().expect("data folder");
    let _ = std::fs::remove_dir_all(&data_dir);
    std::fs::create_dir_all(&data_dir).expect("data folder");
    // Settings as the person left them: the anisette server (the fake) and
    // the language.
    std::fs::write(
        data_dir.join("preferences.json"),
        json!({ "anisetteServer3-1": anisette.url(), "lang": language }).to_string(),
    )
    .expect("preferences");

    let texts = texts_of(language);

    let handle = app.handle().clone();
    keep_event_listeners_busy(handle.clone());
    let run = scenario.run;
    let scenario_name = scenario.name;
    std::thread::spawn(move || {
        let ui = Ui { handle: handle.clone(), answers, next: std::cell::Cell::new(0), texts, scenario: scenario_name };
        let outcome = std::panic::catch_unwind(AssertUnwindSafe(|| {
            ui.wait_ready();
            ui.opened_well();
            run(&ui, &fakes);
        }));
        if outcome.is_err() {
            eprintln!("iPhone: {:#?}\nApple: {:#?}", fakes.iphone.log(), fakes.apple.log());
        }
        let _ = std::fs::remove_dir_all(&data_dir);
        // Not handle.exit(code): the event loop ends the process with 0.
        end_now(if outcome.is_ok() { 0 } else { 1 });
    });
    app.run(|_, _| {});
    unreachable!("the window's event loop returned");
}

/// Ends the process as it is. `exit` would first undo what the window, on
/// the main thread, still uses: a scenario that had passed then crashed, now
/// and again, under Linux.
fn end_now(code: i32) -> ! {
    let _ = std::io::stderr().flush();
    let _ = std::io::stdout().flush();
    #[cfg(unix)]
    {
        unsafe extern "C" {
            fn _exit(code: i32) -> !;
        }
        unsafe { _exit(code) }
    }
    #[cfg(not(unix))]
    std::process::exit(code)
}

/// The person's first time: picks the iPhone, taps Trust, signs in with a
/// code, installs, and sees Cartouche installed.
fn first_install(ui: &Ui, f: &Fakes) {
    let version = VERSION;
    let name = f.iphone.config().name.clone();

    ui.wait_text(&ui.t("steps.iphone_title"));
    ui.wait_text(&name);
    ui.wait_text(&ui.t_with("install.latest", &[("version", version)]));
    ui.wait_text(&ui.t("install.needs_both"));
    // The window as it opens.
    ui.capture("opened", ".workspace");
    // Not paired yet: the window waits for the person to pick it.
    assert_eq!(f.iphone.state().pair_setups, 0);
    ui.click(&name);
    ui.wait_text(&ui.t("device.selected"));
    assert_eq!(f.iphone.state().pair_setups, 1);
    ui.wait_text(&ui.t("install.not_installed"));
    // The Apple Account's step, before anything is typed.
    ui.capture("sign-in", ".steps > .step:nth-child(2)");

    ui.type_into(&ui.t("apple_id.email_placeholder"), EMAIL);
    ui.type_into("password", PASSWORD);
    ui.click(&ui.t("apple_id.login"));
    ui.wait_text(&ui.t("apple_id.two_factor_title"));
    ui.capture("code", ".modal");
    ui.type_into(&ui.t("apple_id.verification_placeholder"), &f.code);
    ui.click(&ui.t("apple_id.submit"));
    ui.wait_text(&ui.t("apple_id.logged_in_as"));
    ui.wait_text(EMAIL);
    // Remembered, as the box is ticked by default.
    ui.wait_text(&ui.t("apple_id.saved_logins"));
    assert_eq!(f.keychain.password(&f.keyring_service, EMAIL).as_deref(), Some(PASSWORD));

    ui.click(&ui.t_with("install.button", &[("version", version)]));
    ui.wait_text(&ui.t("operations.install_success_title"));
    ui.wait_text(&ui.t("operations.install_success_message"));
    for step in ["install_step_download", "install_step_install", "install_step_pairing"] {
        assert!(ui.has_text(&ui.t(&format!("operations.{step}"))), "{step}");
    }
    assert_eq!(f.installed().as_deref(), Some(version));
    let bundle_id = format!("{BUNDLE_ID}.{}", f.team_id);
    assert!(f.iphone.container_file(&bundle_id, PAIRING_FILE).is_some(), "no pairing file in Cartouche");
    ui.no_raw_keys();

    ui.close_dialog();
    ui.wait_text(&ui.t_with("install.installed", &[("version", version)]));
    ui.wait_text(&ui.t_with("install.update_button", &[("version", version)]));
    ui.no_raw_keys();
}

/// A newer Installer is out (docs/decisions/252.md): the window says so as
/// it opens, above the steps, and its button gives the file for this
/// computer to the person's browser.
fn newer_installer(ui: &Ui, f: &Fakes) {
    let version = next_installer();
    ui.wait_text(&f.iphone.config().name);
    ui.wait_text(&ui.t_with("install.latest", &[("version", VERSION)]));
    ui.wait_text(&ui.t_with("app.newer_installer", &[("version", &version)]));
    ui.capture("newer-installer", ".workspace");
    ui.click(&ui.t("app.newer_installer_download"));
    let file = format!("Cartouche-Installer-{version}-{}", if cfg!(windows) { "Windows.exe" } else { "Mac.dmg" });
    assert_eq!(
        ui.opened(),
        [format!("https://github.com/cartouche-app/Cartouche/releases/download/installer-v{version}/{file}")]
    );
    ui.no_raw_keys();
}

/// Every failure the person can meet on the way, each shown with what to
/// try, then the install going through.
fn everything_goes_wrong(ui: &Ui, f: &Fakes) {
    let version = VERSION;
    let name = f.iphone.config().name.clone();

    // No iPhone plugged in, then one while the window is still listing
    // them, and Refresh: the window lists them again once that list is in.
    ui.wait_text(&ui.t("device.no_devices_found_period"));
    let start = Instant::now();
    while f.usbmuxd.lists_asked() == 0 {
        assert!(start.elapsed() < Duration::from_secs(30), "the window never listed the iPhones");
        std::thread::sleep(Duration::from_millis(50));
    }
    f.usbmuxd.plug(&f.iphone);
    ui.click(&ui.t("common.refresh"));
    f.usbmuxd.release_lists();
    ui.wait_text(&name);

    // GitHub does not answer, then does: a newer Installer is said then.
    let newer = ui.t_with("app.newer_installer", &[("version", &next_installer())]);
    ui.wait_text(&ui.t("install.release_failed"));
    assert!(!ui.has_text(&newer), "a newer Installer without GitHub");
    f.github.state().source_status = None;
    f.github.state().api_status = None;
    ui.click(&ui.t("common.retry"));
    ui.wait_text(&ui.t_with("install.latest", &[("version", version)]));
    ui.wait_text(&newer);

    // Don't Trust, then Trust.
    f.iphone.set_trust(Trust::Refuse);
    ui.click(&name);
    ui.wait_text(&ui.t_with("error.title", &[("msg", &ui.t("device.failed_select"))]));
    ui.wait_text(&ui.suggestion("trust"));
    ui.no_raw_keys();
    ui.close_dialog();
    f.iphone.set_trust(Trust::Accept);
    ui.click(&name);
    ui.wait_text(&ui.t("device.selected"));

    // A wrong password, then the right one; a wrong code, then the right one.
    ui.type_into(&ui.t("apple_id.email_placeholder"), EMAIL);
    ui.type_into("password", "Wrong-Horse-8");
    ui.click(&ui.t("apple_id.login"));
    ui.wait_text(&ui.t_with("error.title", &[("msg", &ui.t("apple_id.login_failed"))]));
    ui.wait_text(&ui.suggestion("auth"));
    ui.no_raw_keys();
    ui.close_dialog();
    ui.type_into("password", PASSWORD);
    ui.click(&ui.t("apple_id.login"));
    ui.wait_text(&ui.t("apple_id.two_factor_title"));
    ui.type_into(&ui.t("apple_id.verification_placeholder"), "135791");
    ui.click(&ui.t("apple_id.submit"));
    // Asked again, once Apple has refused the code and the field is empty.
    let start = Instant::now();
    while !f.apple.log().iter().any(|l| l.contains("wrong code")) {
        assert!(start.elapsed() < Duration::from_secs(30), "Apple never saw the wrong code");
        std::thread::sleep(Duration::from_millis(50));
    }
    ui.step(&format!(
        "await __ui.waitFor(() => __ui.value({0}) === '', 'an empty code field'); return true;",
        js(&ui.t("apple_id.verification_placeholder"))
    ));
    ui.wait_text(&ui.t("apple_id.two_factor_title"));
    ui.type_into(&ui.t("apple_id.verification_placeholder"), &f.code);
    ui.click(&ui.t("apple_id.submit"));
    ui.wait_text(&ui.t("apple_id.logged_in_as"));

    // The download fails: the step says so, with what to try.
    f.github.state().asset_status = Some(500);
    ui.click(&ui.t_with("install.button", &[("version", version)]));
    ui.wait_text(&ui.t("operation.failed"));
    ui.wait_text(&ui.suggestion("download"));
    ui.no_raw_keys();
    assert!(f.installed().is_none());
    ui.close_dialog();

    // Then it goes through.
    f.github.state().asset_status = None;
    ui.click(&ui.t_with("install.button", &[("version", version)]));
    ui.wait_text(&ui.t("operations.install_success_title"));
    assert_eq!(f.installed().as_deref(), Some(version));
    ui.close_dialog();
    ui.wait_text(&ui.t_with("install.installed", &[("version", version)]));
}

/// A computer whose keychain refuses everything: the window says the
/// password will not be kept, and installs all the same.
fn without_a_keychain(ui: &Ui, f: &Fakes) {
    let version = VERSION;
    let name = f.iphone.config().name.clone();

    ui.wait_text(&ui.t("apple_id.no_keyring_available"));
    assert!(!ui.has_text(&ui.t("apple_id.save_credentials")));
    ui.click(&name);
    ui.wait_text(&ui.t("device.selected"));
    ui.type_into(&ui.t("apple_id.email_placeholder"), EMAIL);
    ui.type_into("password", PASSWORD);
    ui.click(&ui.t("apple_id.login"));
    ui.type_into(&ui.t("apple_id.verification_placeholder"), &f.code);
    ui.click(&ui.t("apple_id.submit"));
    ui.wait_text(&ui.t("apple_id.logged_in_as"));
    assert!(!ui.has_text(&ui.t("apple_id.saved_logins")), "listed as saved without a keychain");
    assert!(f.keychain.users(&f.keyring_service).is_empty());

    ui.click(&ui.t_with("install.button", &[("version", version)]));
    ui.wait_text(&ui.t("operations.install_success_title"));
    assert_eq!(f.installed().as_deref(), Some(version));
}

/// A player with a signing certificate of their own: picks the iPhone, then
/// "Certificate (.p12)" over the Apple Account, the .p12 and a profile made
/// for one other app, whose identifier the window says Cartouche takes,
/// then a profile for other apps alone, which it names at once, then the
/// right profile, which it says has no Increased Memory Limit, types its
/// password, and installs, without an Apple ID.
fn own_certificate(ui: &Ui, f: &Fakes) {
    let version = VERSION;
    let name = f.iphone.config().name.clone();
    // In the installer's data folder, which goes once the scenario ends.
    let dir = ui.handle.path().app_data_dir().expect("data folder").join("own-certificate");
    std::fs::create_dir_all(&dir).expect("folder");
    let mut own = f.apple.own_signing(&[f.iphone.udid()]);
    // The same certificate with a profile made for one other app, as some
    // certificates are sold.
    let one_app = "app.walnut8211.radish6181";
    let wildcard = own.entitlements()["application-identifier"].clone();
    let app_id = format!("{}.{one_app}", own.team_id);
    own.entitlements().insert("application-identifier".into(), app_id.into());
    let one = own.write(&dir);
    own.entitlements().insert("application-identifier".into(), wildcard);
    own.entitlements().remove("com.apple.developer.kernel.increased-memory-limit");
    let files = own.write(&dir);
    let other_app = "com.example.*";
    let mut other = f.apple.own_signing(&[f.iphone.udid()]);
    let app_id = format!("{}.{other_app}", other.team_id);
    other.entitlements().insert("application-identifier".into(), app_id.into());
    let other = other.write(&dir);
    let file_name = |path: &std::path::Path| path.file_name().unwrap().to_string_lossy().to_string();

    ui.wait_text(&name);
    ui.click(&name);
    ui.wait_text(&ui.t("device.selected"));
    ui.click(&ui.t("signing.mode_certificate"));
    ui.wait_text(&ui.t("signing.hint"));
    ui.wait_text(&ui.t("signing.install_hint"));
    ui.wait_text(&ui.t("signing.needs_ready"));
    // The certificate's step, as it opens.
    ui.capture("own-certificate", ".steps > .step:nth-child(2)");
    ui.choose_files(&[&files.p12, &one.profile, &other.profile, &files.profile]);
    ui.click(&ui.t("signing.choose_p12"));
    ui.wait_text(&file_name(&files.p12));
    // A profile made for one other app: the window says Cartouche takes
    // its identifier, and lets it install.
    ui.click(&ui.t("signing.choose_profile"));
    ui.wait_text(&ui.t_with("signing.profile_installs_as", &[("app", one_app)]));
    assert!(!ui.has_text(&ui.t("signing.needs_ready")), "not ready with a profile made for one app");
    ui.capture("own-certificate-one-app", ".steps > .step:nth-child(2)");
    // With that app on the iPhone, the installer stops before Cartouche
    // replaces it, and says what to do.
    f.iphone.preinstall(one_app, "2.1", false);
    f.iphone.state().apps.get_mut(one_app).expect("preinstalled").info.insert("CFBundleDisplayName".into(), "Signer".into());
    ui.type_into("password", &files.password);
    ui.click(&ui.t_with("install.button", &[("version", version)]));
    ui.wait_text(&ui.suggestion("profile_app_installed"));
    ui.wait_text(&format!("Signer already uses {one_app}"));
    ui.error_lines_in_sight();
    ui.capture("own-certificate-one-app-installed", ".modal");
    ui.no_raw_keys();
    ui.close_dialog();
    assert_eq!(f.installed(), None, "installed over the profile's app");
    f.iphone.state().apps.remove(one_app);
    // Other apps' profile: named at once, and Install stays off.
    ui.click(&ui.t("signing.choose_profile"));
    ui.wait_text(&file_name(&other.profile));
    let named = ui.t_with("signing.profile_other_app", &[("app", other_app)]);
    ui.wait_text(&named);
    ui.wait_text(&ui.t("signing.needs_ready"));
    assert!(!ui.has_text(&ui.t_with("signing.profile_installs_as", &[("app", one_app)])), "one app's profile still named");
    ui.click(&ui.t("signing.choose_profile"));
    ui.wait_text(&file_name(&files.profile));
    assert!(!ui.has_text(&named), "another app's profile still named");
    ui.wait_text(&ui.t("signing.no_memory_limit"));
    assert!(!ui.has_text(&ui.t("signing.needs_ready")), "not ready with an iPhone, a certificate and a profile");
    ui.type_into("password", &files.password);
    // The certificate's step, both files chosen.
    ui.capture("own-certificate-chosen", ".steps > .step:nth-child(2)");
    ui.no_raw_keys();

    ui.click(&ui.t_with("install.button", &[("version", version)]));
    ui.wait_text(&ui.t("operations.install_success_title"));
    ui.wait_text(&ui.t("signing.success_message"));
    for step in ["signing.step_install", "signing.step_handoff"] {
        assert!(ui.has_text(&ui.t(step)), "{step}");
    }
    assert_eq!(f.installed().as_deref(), Some(version));
    let app = f.iphone.app(BUNDLE_ID).expect("installed");
    assert_eq!(app.bundle_id, BUNDLE_ID);
    assert_eq!(app.signature.signer_certificate, own.certificate);
    assert!(f.iphone.container_file(BUNDLE_ID, "Documents/CartoucheSigning.plist").is_some(), "no certificate in Cartouche");
    assert_eq!(f.apple.log(), Vec::<String>::new(), "Apple was asked");
    ui.no_raw_keys();

    ui.close_dialog();
    ui.wait_text(&ui.t_with("install.installed", &[("version", version)]));
    ui.wait_text(&ui.t_with("install.update_button", &[("version", version)]));
}

/// Apple will not register one more iPhone on the Apple Account's team
/// (5405, issue #510): the failed step says so in the player's language,
/// with what to do, Apple's own words under More details, without the files
/// of the code, and asks for no issue, as only Apple decides. The pictures
/// come first, as the player sees the step, then with More details open.
fn max_devices(ui: &Ui, f: &Fakes) {
    let version = VERSION;
    let name = f.iphone.config().name.clone();

    ui.wait_text(&name);
    ui.click(&name);
    ui.wait_text(&ui.t("device.selected"));
    ui.type_into(&ui.t("apple_id.email_placeholder"), EMAIL);
    ui.type_into("password", PASSWORD);
    ui.click(&ui.t("apple_id.login"));
    ui.wait_text(&ui.t("apple_id.two_factor_title"));
    ui.type_into(&ui.t("apple_id.verification_placeholder"), &f.code);
    ui.click(&ui.t("apple_id.submit"));
    ui.wait_text(&ui.t("apple_id.logged_in_as"));

    let refusal = "Your development team has reached the maximum number of registered iPhone devices.";
    f.apple.fail_next("addDevice", Failure::Developer(5405, refusal.into()));
    ui.click(&ui.t_with("install.button", &[("version", version)]));
    ui.wait_text(&ui.t("operation.failed"));
    ui.capture("max-devices", ".modal");
    let apples_words_at_first = ui.has_text(refusal);
    ui.click(&ui.t("common.more_details"));
    ui.wait_text(&format!("Developer error 5405: {refusal}"));
    ui.error_lines_in_sight();
    ui.capture("max-devices-details", ".modal");

    ui.wait_text(&ui.t_with("error.explanations.max_devices", &[("device", "iPhone")]));
    assert!(!apples_words_at_first, "Apple's words in place of the window's");
    let suggestions = ui.texts["error"]["suggestions"]["max_devices"].as_array().expect("max_devices' suggestions");
    assert_eq!(suggestions.len(), 2);
    for suggestion in suggestions {
        let suggestion = suggestion.as_str().expect("a suggestion").replace("{{device}}", "iPhone");
        // Up to its link, which shows its own words.
        ui.wait_text(suggestion.split("((").next().unwrap().trim());
    }
    let issue = ui.t("error.support_message").replace("<issues>", "").replace("</issues>", "");
    assert!(!ui.has_text(&issue), "asks for an issue");
    assert!(!ui.has_text(".rs:"), "the files of the code shown");
    ui.no_raw_keys();
    assert_eq!(f.installed(), None);
}

/// Apple refuses every anisette machine the sign-in comes from, before the
/// password (-29004, issue #591): the window says in the player's language
/// that the password is not the problem, with what to do, Apple's own words
/// under More details. Once Apple takes one, a machine it refuses first is
/// nothing the window tells. The pictures come first, as the player sees the
/// dialog, then with More details open.
fn machine_refused(ui: &Ui, f: &Fakes) {
    let sign_in = || {
        ui.type_into(&ui.t("apple_id.email_placeholder"), EMAIL);
        ui.type_into("password", PASSWORD);
        ui.click(&ui.t("apple_id.login"));
    };
    let refusal = "This action could not be completed due to possible environment mismatch.";
    f.apple.refuse_next_machines(u32::MAX);
    sign_in();
    ui.wait_text(&ui.t_with("error.title", &[("msg", &ui.t("apple_id.login_failed"))]));
    ui.capture("machine-refused", ".modal");
    // The report the dialog measures, and does not show, aside.
    let report_at_first = ui.step("return !!document.querySelector('.modal .error-inner:not(.error-details-measure)');");
    ui.click(&ui.t("common.more_details"));
    ui.wait_text(&format!("Auth error -29004: {refusal}"));
    ui.error_lines_in_sight();
    ui.capture("machine-refused-details", ".modal");

    ui.wait_text(&ui.t("error.explanations.machine_refused"));
    assert_eq!(report_at_first, json!(false), "Apple's words in place of the window's");
    ui.wait_text(&ui.suggestion("machine_refused"));
    assert!(!ui.has_text(&ui.suggestion("auth")), "asks to check the password");
    ui.no_raw_keys();
    ui.close_dialog();

    f.apple.refuse_next_machines(1);
    sign_in();
    ui.wait_text(&ui.t("apple_id.two_factor_title"));
    ui.type_into(&ui.t("apple_id.verification_placeholder"), &f.code);
    ui.click(&ui.t("apple_id.submit"));
    ui.wait_text(&ui.t("apple_id.logged_in_as"));
}

/// The code Apple sent is not typed. Cancel, in the dialog that asks for it,
/// ends the sign-in without a word, for the player to sign in again. Left
/// open, the dialog goes with the sign-in once that has waited long enough,
/// and the window says in the player's language why it stopped and where to
/// get a code, the installer's own words under More details. What it copies
/// starts with the installer's version and the system.
fn no_code(ui: &Ui, f: &Fakes) {
    let sign_in = || {
        ui.type_into(&ui.t("apple_id.email_placeholder"), EMAIL);
        ui.type_into("password", PASSWORD);
        // Waits for the button, off as long as another sign-in is under way.
        ui.click(&ui.t("apple_id.login"));
        ui.wait_text(&ui.t("apple_id.two_factor_title"));
    };
    let failed = ui.t_with("error.title", &[("msg", &ui.t("apple_id.login_failed"))]);
    sign_in();
    ui.click(&ui.t("common.cancel"));
    ui.wait_dialogs(0);

    sign_in();
    assert!(!ui.has_text(&failed), "a cancelled sign-in told as a failure");
    ui.wait_text(&failed);
    // Its own dialog, and the code's no longer behind it.
    ui.wait_dialogs(1);
    ui.capture("no-code", ".modal");
    ui.wait_text(&ui.t("error.explanations.no_code"));
    for suggestion in ui.texts["error"]["suggestions"]["no_code"].as_array().expect("no_code's suggestions") {
        ui.wait_text(suggestion.as_str().expect("a suggestion"));
    }
    let report = "No answer about the two-factor code came from the window within 5 seconds";
    ui.click(&ui.t("common.more_details"));
    ui.wait_text(report);
    ui.capture("no-code-details", ".modal");
    ui.no_raw_keys();

    let about = ui.step("return await window.__TAURI_INTERNALS__.invoke('about');");
    assert_eq!(ui.copied(&ui.t("common.copy_to_clipboard")), format!("```\n{}\n{report}\n```", about.as_str().expect("about")));
    ui.close_dialog();
    ui.wait_dialogs(0);

    sign_in();
    ui.type_into(&ui.t("apple_id.verification_placeholder"), &f.code);
    ui.click(&ui.t("apple_id.submit"));
    ui.wait_text(&ui.t("apple_id.logged_in_as"));
}

/// An operation's events reach the window after its command has answered,
/// as they can on a Mac, which hands the window each event by its main
/// thread and the answer another way (run 47623246450: the failed download
/// never showed, and the dialog waited for good, without a button). Each
/// comes half a second late here, or never once the window has stopped
/// listening. The answer ends the dialog all the same: a download that
/// fails, with what to try, then Cartouche installed, then its pairing file
/// put back.
fn late_events(ui: &Ui, f: &Fakes) {
    let version = VERSION;
    let name = f.iphone.config().name.clone();

    ui.wait_text(&name);
    ui.click(&name);
    ui.wait_text(&ui.t("device.selected"));
    ui.type_into(&ui.t("apple_id.email_placeholder"), EMAIL);
    ui.type_into("password", PASSWORD);
    ui.click(&ui.t("apple_id.login"));
    ui.wait_text(&ui.t("apple_id.two_factor_title"));
    ui.type_into(&ui.t("apple_id.verification_placeholder"), &f.code);
    ui.click(&ui.t("apple_id.submit"));
    ui.wait_text(&ui.t("apple_id.logged_in_as"));
    ui.delay_events("operation_", Duration::from_millis(500));

    // The download fails: its step says so, with what to try, though the
    // event that says it comes once the window has stopped listening.
    f.github.state().asset_status = Some(500);
    ui.click(&ui.t_with("install.button", &[("version", version)]));
    ui.wait_text(&ui.t("operation.failed"));
    ui.wait_text(&ui.suggestion("download"));
    assert_eq!(ui.steps_showing("operation-error"), [ui.t("operations.install_step_download")]);
    assert_eq!(ui.steps_showing("operation-skipped").len(), 2, "the steps after the download");
    let dropped = wait_dropped(ui, 0);
    ui.wait_text(&ui.t("operation.failed"));
    ui.no_raw_keys();
    assert!(f.installed().is_none());
    ui.close_dialog();

    // Then it goes through: every step done, though the last ones' events
    // come once the window has stopped listening.
    f.github.state().asset_status = None;
    ui.click(&ui.t_with("install.button", &[("version", version)]));
    ui.wait_text(&ui.t("operations.install_success_title"));
    ui.wait_text(&ui.t("operations.install_success_message"));
    assert_eq!(f.installed().as_deref(), Some(version));
    let steps: Vec<String> = ["install_step_download", "install_step_install", "install_step_pairing"]
        .iter()
        .map(|step| ui.t(&format!("operations.{step}")))
        .collect();
    assert_eq!(ui.steps_showing("operation-check"), steps);
    let dropped = wait_dropped(ui, dropped);
    ui.wait_text(&ui.t("operations.install_success_title"));
    ui.no_raw_keys();
    ui.close_dialog();
    ui.wait_text(&ui.t_with("install.installed", &[("version", version)]));

    // The pairing file put back, its one step done.
    ui.click(&ui.t("install.place_pairing"));
    ui.wait_text(&ui.t("operations.pairing_success_title"));
    assert_eq!(ui.steps_showing("operation-check"), [ui.t("operations.install_step_pairing")]);
    wait_dropped(ui, dropped);
    ui.no_raw_keys();
    ui.close_dialog();
}

/// Waits until the window has had more than `before` events once it had
/// stopped listening to them, which [`Ui::delay_events`] held back: proof
/// that the dialog ended on the command's answer, before its events.
fn wait_dropped(ui: &Ui, before: u64) -> u64 {
    let start = Instant::now();
    loop {
        let (_, dropped) = ui.late_events();
        if dropped > before {
            return dropped;
        }
        assert!(start.elapsed() < Duration::from_secs(10), "no event came after the answer");
        std::thread::sleep(Duration::from_millis(100));
    }
}
