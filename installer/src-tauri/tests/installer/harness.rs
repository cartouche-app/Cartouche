//! The installer as its window drives it, with fakes all around: an iPhone
//! behind usbmuxd, Apple, an anisette server, GitHub and a keychain in
//! memory (README.md). Every test starts its own, and calls the commands
//! the window calls, with the same arguments.

use std::{
    collections::VecDeque,
    path::{Path, PathBuf},
    sync::{
        Arc, Mutex, Once,
        atomic::{AtomicU32, Ordering},
        mpsc,
    },
    time::Duration,
};

pub use cartouche_installer_fakes::{
    AccountConfig, FakeAnisette, FakeApple, FakeGithub, FakeIphone, FakeUsbmuxd, IphoneConfig,
    MemoryKeychain, Trust, TwoFactor,
    apple::{Failure, OwnFiles, OwnSigning},
    github::{BUNDLE_ID, UPDATE_KEY, UPDATE_SEED},
    ipa::{CartoucheIpa, other_app_ipa, with_link},
};
pub use cartouche_installer_lib::anisette::{MACHINES, PAUSES};
use cartouche_installer_lib::{
    Environment, SILENCE,
    anisette::SERVERS,
    http_client,
    update_signature::{self, Rule, Settings},
};
use idevice::usbmuxd::UsbmuxdAddr;
/// Where isideload keeps the anisette machine, in the keychain or the data
/// folder.
pub use isideload::anisette::remote_v3::ANISETTE_STATE_KEY;
use isideload::util::{keyring_storage::KeyringStorage, storage::SideloadingStorage};
use serde_json::{Value, json};
use tauri::{
    Emitter, Listener, Manager, WebviewWindow,
    ipc::{CallbackFn, InvokeBody, InvokeResponse},
    test::{INVOKE_KEY, MockRuntime, mock_builder, mock_context, noop_assets},
    webview::InvokeRequest,
};
use tauri_plugin_store::StoreExt;

/// The version of the installer the tests start.
pub const INSTALLER_VERSION: &str = "0.2.9";
pub const EMAIL: &str = "camille.testeur@example.com";
/// The account's at the fake Apple. A test signs in with
/// `h.account.password`: CodeQL reports a constant given as a password.
pub const PASSWORD: &str = "Correct-Horse-7";
/// Where Cartouche's built-in SideStore reads the pairing file, in
/// Cartouche's container.
pub const PAIRING_FILE: &str = "Documents/SideStore/Documents/ALTPairingFile.mobiledevicepairing";
/// Where isideload up to 0.5, and the Installer with it, kept the anisette
/// machine.
pub const OLD_ANISETTE_STATE_KEY: &str = "anisette_state";
/// How long one command may take before the test fails: far more than any
/// takes against the fakes, far less than the installer's own waits (five
/// minutes for a code, as for the certificates).
const COMMAND_TIMEOUT: Duration = Duration::from_secs(100);

static COUNTER: AtomicU32 = AtomicU32::new(0);

/// A number no other harness of this run has.
fn next() -> u32 {
    COUNTER.fetch_add(1, Ordering::Relaxed)
}

/// What a test starts with, before it changes anything.
pub struct Setup {
    pub iphone: IphoneConfig,
    pub account: AccountConfig,
    /// false: every call to the keychain fails, as on a computer without
    /// one or with it locked.
    pub keychain_works: bool,
    /// false: nothing answers at usbmuxd's address, as on a PC without
    /// Apple's drivers.
    pub usbmuxd_running: bool,
    /// What the installer does with a release without a signature: the rule
    /// app/update-signing.env gives this build, unless a test checks another.
    pub update_rule: Rule,
    /// How long GitHub may stay quiet before the installer gives up on it:
    /// as in the app, unless a test waits for that.
    pub github_silence: Duration,
    /// How long a sign-in waits for the code before it stops: as in the
    /// app, unless a test waits for that.
    pub code_wait: Option<Duration>,
}

impl Default for Setup {
    fn default() -> Self {
        Setup {
            iphone: IphoneConfig::iphone_17_pro(1),
            account: AccountConfig::new(EMAIL, PASSWORD),
            keychain_works: true,
            usbmuxd_running: true,
            update_rule: update_signature::settings().rule,
            github_silence: SILENCE,
            code_wait: None,
        }
    }
}

/// What the person at the window answers, when the installer asks.
#[derive(Default)]
struct Answers {
    /// Two-factor codes, in order; then the account's own.
    codes: VecDeque<String>,
    /// Answers to "Too many certificates": the serials to revoke, or None
    /// to cancel; then None.
    certificates: VecDeque<Option<Vec<String>>>,
    /// The test answers itself, when it chooses (`answer_by_hand`).
    by_hand: bool,
}

pub struct Harness {
    pub app: tauri::App<MockRuntime>,
    pub window: WebviewWindow<MockRuntime>,
    pub usbmuxd: FakeUsbmuxd,
    pub iphone: FakeIphone,
    pub apple: FakeApple,
    /// The anisette server chosen in Settings.
    pub anisette: FakeAnisette,
    /// The others Settings lists after it, in its order.
    pub other_anisettes: Vec<FakeAnisette>,
    pub github: FakeGithub,
    pub keychain: MemoryKeychain,
    /// The keychain service of this test's entries: no other test's.
    pub keyring_service: String,
    pub team_id: String,
    pub account: AccountConfig,
    /// A folder of this test's own, for the IPAs it makes.
    pub dir: PathBuf,
    /// The app's identifier, which names its data folder.
    identifier: String,
    usbmuxd_addr: std::net::SocketAddr,
    update_rule: Rule,
    github_silence: Duration,
    code_wait: Option<Duration>,
    events: Arc<Mutex<Vec<(String, Value)>>>,
    answers: Arc<Mutex<Answers>>,
    versions: Mutex<Vec<String>>,
}

/// A command sent, whose answer comes later.
pub struct Pending {
    cmd: String,
    rx: mpsc::Receiver<Result<Value, Value>>,
}

impl Pending {
    pub fn wait(self) -> Result<Value, Value> {
        self.wait_for(COMMAND_TIMEOUT)
    }

    pub fn wait_for(self, timeout: Duration) -> Result<Value, Value> {
        self.rx
            .recv_timeout(timeout)
            .unwrap_or_else(|_| panic!("{} did not answer within {timeout:?}", self.cmd))
    }

    /// The answer, if it came already.
    pub fn try_wait(&self) -> Option<Result<Value, Value>> {
        self.rx.try_recv().ok()
    }
}

/// Calls a command as the window does: its answer comes later.
fn invoke_on(window: &WebviewWindow<MockRuntime>, cmd: &str, args: Value) -> Pending {
    let (tx, rx) = mpsc::channel();
    let request = InvokeRequest {
        cmd: cmd.into(),
        callback: CallbackFn(0),
        error: CallbackFn(1),
        url: if cfg!(windows) { "http://tauri.localhost" } else { "tauri://localhost" }
            .parse()
            .unwrap(),
        body: InvokeBody::Json(args),
        headers: Default::default(),
        invoke_key: INVOKE_KEY.to_string(),
    };
    let webview: &tauri::Webview<MockRuntime> = window.as_ref();
    webview.clone().on_message(
        request,
        Box::new(move |_webview, _cmd, response, _callback, _error| {
            let _ = tx.send(match response {
                InvokeResponse::Ok(body) => Ok(body.deserialize::<Value>().unwrap_or(Value::Null)),
                InvokeResponse::Err(error) => Err(error.0),
            });
        }),
    );
    Pending { cmd: cmd.to_string(), rx }
}

/// Tauri's event listeners held by another thread (`hold_event_listeners`),
/// until this is dropped.
pub struct HeldListeners {
    release: mpsc::Sender<()>,
    unlistening: Option<std::thread::JoinHandle<()>>,
}

impl Drop for HeldListeners {
    fn drop(&mut self) {
        let _ = self.release.send(());
        if let Some(thread) = self.unlistening.take() {
            let _ = thread.join();
        }
    }
}

fn init_logging() {
    static ONCE: Once = Once::new();
    ONCE.call_once(|| {
        // CARTOUCHE_TEST_LOG=1 shows what the installer and the fakes did,
        // under each test that fails.
        if std::env::var_os("CARTOUCHE_TEST_LOG").is_some() {
            let _ = tracing_subscriber::fmt()
                .with_max_level(tracing::Level::DEBUG)
                .with_test_writer()
                .try_init();
        }
    });
}

impl Harness {
    pub fn start(setup: Setup) -> Harness {
        init_logging();
        let n = next();
        let keychain = cartouche_installer_fakes::keychain::install();
        let keyring_service = format!("cartouche-installer-test-{}-{n}", std::process::id());
        if !setup.keychain_works {
            keychain.break_service(&keyring_service);
        }
        let (usbmuxd, apple, anisette, github) = tauri::async_runtime::block_on(async {
            (
                FakeUsbmuxd::start().await.expect("fake usbmuxd"),
                FakeApple::start().await,
                FakeAnisette::start().await,
                FakeGithub::start().await,
            )
        });
        // As many servers as the installer's own list.
        let other_anisettes: Vec<FakeAnisette> = SERVERS.iter().skip(1).map(|_| start_anisette()).collect();
        let anisettes = anisette_urls(&anisette, &other_anisettes);
        let iphone = FakeIphone::new(setup.iphone);
        usbmuxd.plug(&iphone);
        let team_id = apple.add_account(setup.account.clone());
        let usbmuxd_addr = if setup.usbmuxd_running {
            usbmuxd.addr()
        } else {
            // A port nothing listens on any more.
            std::net::TcpListener::bind("127.0.0.1:0").and_then(|l| l.local_addr()).expect("free port")
        };
        // Its own data folder (the store, and the files without a keychain).
        let identifier = format!(
            "io.github.clabeuhtegrite.cartouche.installer.tests.p{}n{n}",
            std::process::id()
        );
        let (app, window) = build(
            &identifier,
            environment(
                &github,
                &apple,
                anisettes,
                usbmuxd_addr,
                &keyring_service,
                setup.update_rule,
                setup.github_silence,
                setup.code_wait,
            ),
        );

        let dir = std::env::temp_dir().join(format!("cartouche-installer-tests-{}-{n}", std::process::id()));
        std::fs::create_dir_all(&dir).expect("test folder");

        let harness = Harness {
            app,
            window,
            usbmuxd,
            iphone,
            apple,
            anisette,
            other_anisettes,
            github,
            keychain,
            keyring_service,
            team_id,
            account: setup.account,
            dir,
            identifier,
            usbmuxd_addr,
            update_rule: setup.update_rule,
            github_silence: setup.github_silence,
            code_wait: setup.code_wait,
            events: Arc::default(),
            answers: Arc::default(),
            versions: Mutex::default(),
        };
        harness.record_events();
        harness.answer_questions();
        harness
    }

    pub fn new() -> Harness {
        Self::start(Setup::default())
    }

    /// Quits the installer and opens it again: the same computer, its
    /// keychain and data folder, the same iPhone and Apple ID.
    pub fn restart(&mut self) {
        self.close_store();
        let (app, window) = build(
            &self.identifier,
            environment(
                &self.github,
                &self.apple,
                anisette_urls(&self.anisette, &self.other_anisettes),
                self.usbmuxd_addr,
                &self.keyring_service,
                self.update_rule,
                self.github_silence,
                self.code_wait,
            ),
        );
        let old = std::mem::replace(&mut self.app, app);
        self.window = window;
        drop(old);
        self.record_events();
        self.answer_questions();
    }

    fn close_store(&self) {
        // The store writes data.json a moment after a change: write it now,
        // and close it.
        if let Ok(store) = self.app.store("data.json") {
            let _ = store.save();
            store.close_resource();
        }
    }

    /// The Apple IDs the window lists as saved, from the store.
    pub fn saved_ids(&self) -> Vec<String> {
        let store = self.app.store("data.json").expect("store");
        store
            .get("ids")
            .and_then(|v| v.as_array().cloned())
            .unwrap_or_default()
            .iter()
            .filter_map(|v| v.as_str().map(str::to_string))
            .collect()
    }

    fn record_events(&self) {
        for name in [
            "operation_install_cartouche",
            "operation_place_cartouche_pairing",
            "2fa-required",
            "max-certs-reached",
        ] {
            let events = self.events.clone();
            self.app.listen_any(name, move |event| {
                let payload = serde_json::from_str(event.payload()).unwrap_or(Value::Null);
                events.lock().unwrap().push((name.to_string(), payload));
            });
        }
    }

    /// Answers the installer's questions as the window does: a code when it
    /// asks for one, and the certificates to revoke, each by its command,
    /// as soon as the question comes.
    fn answer_questions(&self) {
        for question in ["2fa-required", "max-certs-reached"] {
            let answers = self.answers.clone();
            let window = self.window.clone();
            let default_code = self.account.code.clone();
            self.app.listen_any(question, move |_| {
                let (cmd, args) = {
                    let mut answers = answers.lock().unwrap();
                    if answers.by_hand {
                        return;
                    }
                    if question == "2fa-required" {
                        let code = answers.codes.pop_front().unwrap_or_else(|| default_code.clone());
                        ("answer_two_factor_code", json!({ "code": code }))
                    } else {
                        ("answer_max_certs", json!({ "revoke": answers.certificates.pop_front().unwrap_or(None) }))
                    }
                };
                // Its answer comes later, from the command.
                let _ = invoke_on(&window, cmd, args);
            });
        }
    }

    /// The two-factor codes the person types, in order, before the right one.
    pub fn type_codes(&self, codes: &[&str]) {
        self.answers.lock().unwrap().codes.extend(codes.iter().map(|c| c.to_string()));
    }

    /// What the person answers to "Too many certificates".
    pub fn answer_certificates(&self, answer: Option<Vec<String>>) {
        self.answers.lock().unwrap().certificates.push_back(answer);
    }

    /// From now on, the questions wait for the test's own answers:
    /// `type_code_now`, `choose_certificates_now`.
    pub fn answer_by_hand(&self) {
        self.answers.lock().unwrap().by_hand = true;
    }

    /// The window's Submit, with this code: whether the installer was
    /// waiting for one.
    pub fn type_code_now(&self, code: &str) -> bool {
        self.invoke("answer_two_factor_code", json!({ "code": code })) == Ok(json!(true))
    }

    /// The window's Cancel in place of a code: whether the installer was
    /// waiting for one.
    pub fn cancel_code_now(&self) -> bool {
        self.invoke("answer_two_factor_code", json!({ "code": null })) == Ok(json!(true))
    }

    /// The window's Continue under "Too many certificates", with these to
    /// revoke (None: Cancel): whether the installer was asking.
    pub fn choose_certificates_now(&self, revoke: Option<Vec<String>>) -> bool {
        self.invoke("answer_max_certs", json!({ "revoke": revoke })) == Ok(json!(true))
    }

    /// Tauri's table of the event listeners in Rust, held by another thread
    /// until the guard is dropped: as at any instant another thread listens,
    /// unlistens or sends an event, the installer each time it logs a line.
    /// While it is held, Tauri sets aside each event sent, until some later
    /// event that has a listener in Rust.
    pub fn hold_event_listeners(&self) -> HeldListeners {
        // A listener whose state takes until the release to drop: Tauri
        // drops it when it is unlistened, holding its table.
        struct SlowToDrop {
            held: mpsc::Sender<()>,
            release: mpsc::Receiver<()>,
        }
        impl Drop for SlowToDrop {
            fn drop(&mut self) {
                let _ = self.held.send(());
                let _ = self.release.recv_timeout(COMMAND_TIMEOUT);
            }
        }
        let (held, held_rx) = mpsc::channel();
        let (release, release_rx) = mpsc::channel();
        let state = SlowToDrop { held, release: release_rx };
        let id = self.app.listen_any("held-listeners", move |_| {
            let _ = &state;
        });
        let (probe, probe_rx) = mpsc::channel();
        self.app.listen_any("held-listeners-probe", move |_| {
            let _ = probe.send(());
        });
        let handle = self.app.handle().clone();
        let unlistening = std::thread::spawn(move || handle.unlisten(id));
        held_rx
            .recv_timeout(Duration::from_secs(10))
            .expect("Tauri's event listeners held by another thread");
        let held = HeldListeners { release, unlistening: Some(unlistening) };
        // Held indeed: an event sent now is set aside.
        self.app.emit("held-listeners-probe", ()).expect("the probe");
        assert!(
            probe_rx.recv_timeout(Duration::from_millis(200)).is_err(),
            "Tauri handed over an event while another thread held its listeners"
        );
        held
    }

    pub fn invoke_later(&self, cmd: &str, args: Value) -> Pending {
        invoke_on(&self.window, cmd, args)
    }

    /// Calls a command as the window does, and waits for its answer: its
    /// value, or the error the window shows ({type, message}).
    pub fn invoke(&self, cmd: &str, args: Value) -> Result<Value, Value> {
        self.invoke_later(cmd, args).wait()
    }

    /// The devices the window lists: those that answered.
    pub fn devices(&self) -> Vec<Value> {
        let listed = self.invoke("list_devices", json!({})).expect("list_devices");
        listed
            .as_array()
            .expect("a list")
            .iter()
            .filter_map(|entry| entry.get("Ok").cloned())
            .collect()
    }

    /// The fake iPhone, as the window lists it.
    pub fn device(&self) -> Value {
        self.devices()
            .into_iter()
            .find(|d| d["udid"] == self.iphone.udid())
            .unwrap_or_else(|| panic!("the iPhone is not listed\n{}", self.report()))
    }

    /// Picks the iPhone in the window: pairs with it if need be.
    pub fn select_device(&self) -> Result<Value, Value> {
        let device = self.device();
        self.invoke("set_selected_device", json!({ "device": device }))
    }

    pub fn has_stored_pairing(&self) -> bool {
        let device = self.device();
        self.invoke("has_stored_rppairing", json!({ "device": device }))
            .expect("has_stored_rppairing")
            .as_bool()
            .expect("a boolean")
    }

    /// Signs in with the account's own email and password.
    pub fn sign_in(&self, save: bool) -> Result<Value, Value> {
        self.sign_in_as(&self.account.email.clone(), &self.account.password.clone(), save)
    }

    pub fn sign_in_as(&self, email: &str, password: &str, save: bool) -> Result<Value, Value> {
        self.sign_in_later(email, password, save).wait()
    }

    /// The window's Sign in, whose answer comes later.
    pub fn sign_in_later(&self, email: &str, password: &str, save: bool) -> Pending {
        self.sign_in_through(&self.anisette.url(), email, password, save)
    }

    /// The same, with another anisette server chosen in Settings.
    pub fn sign_in_through(&self, anisette_server: &str, email: &str, password: &str, save: bool) -> Pending {
        self.invoke_later(
            "login_new",
            json!({
                "email": email,
                "password": password,
                "anisetteServer": anisette_server,
                "saveCredentials": save,
            }),
        )
    }

    /// How many machines each of Settings' anisette servers made, in its
    /// order.
    pub fn machines_made(&self) -> Vec<u32> {
        std::iter::once(&self.anisette).chain(&self.other_anisettes).map(|a| a.state().provisionings).collect()
    }

    /// The anisette machine kept, as isideload wrote it.
    pub fn kept_machine(&self) -> Option<Vec<u8>> {
        self.storage().retrieve_data(ANISETTE_STATE_KEY).expect("the kept machine")
    }

    pub fn keep_machine(&self, machine: &[u8]) {
        self.storage().store_data(ANISETTE_STATE_KEY, machine).expect("the machine to keep");
    }

    fn storage(&self) -> KeyringStorage {
        KeyringStorage::new(self.keyring_service.clone())
    }

    /// The window's Install button: the newest Cartouche from GitHub.
    pub fn install(&self) -> Result<Value, Value> {
        self.install_later().wait()
    }

    /// The same, whose answer comes later.
    pub fn install_later(&self) -> Pending {
        self.invoke_later("install_cartouche_operation", json!({ "ipaPath": null, "importedSigning": null }))
    }

    /// "Install from a file", with this IPA.
    pub fn install_file(&self, path: &Path) -> Result<Value, Value> {
        self.invoke(
            "install_cartouche_operation",
            json!({ "ipaPath": path.to_string_lossy(), "importedSigning": null }),
        )
    }

    /// A signing certificate and a profile of the player's own, for this
    /// iPhone: a wildcard App ID with Increased Memory Limit, of a paid
    /// account Apple's developer website made them for.
    pub fn own_signing(&self) -> OwnSigning {
        self.apple.own_signing(&[self.iphone.udid()])
    }

    /// What the window does as soon as a profile is chosen, under "I have a
    /// signing certificate (.p12)": it checks it, and keeps what it said.
    pub fn check_profile(&self, files: &OwnFiles) -> Result<Value, Value> {
        self.invoke("inspect_signing_profile", json!({ "profilePath": files.profile.to_string_lossy() }))
    }

    /// The window's Install button with the player's own certificate: the
    /// profile checked, then installed with the .p12 and its password.
    pub fn install_own(&self, files: &OwnFiles) -> Result<Value, Value> {
        let checked = self.check_profile(files)?;
        self.install_checked(files, &checked, None)
    }

    /// The same, with the profile as `checked` said it was, from an IPA
    /// file with `ipa`.
    pub fn install_checked(&self, files: &OwnFiles, checked: &Value, ipa: Option<&Path>) -> Result<Value, Value> {
        self.invoke(
            "install_cartouche_operation",
            json!({
                "ipaPath": ipa.map(|path| path.to_string_lossy()),
                "importedSigning": {
                    "p12Path": files.p12.to_string_lossy(),
                    "profilePath": files.profile.to_string_lossy(),
                    "password": files.password,
                    "profileSha256": checked["sha256"],
                },
            }),
        )
    }

    /// The iPhone picked, signed in: what the window has before Install.
    pub fn ready(&self) {
        self.select_device()
            .unwrap_or_else(|e| panic!("pairing failed: {e}\n{}", self.report()));
        self.sign_in(false)
            .unwrap_or_else(|e| panic!("sign-in failed: {e}\n{}", self.report()));
    }

    /// A version of Cartouche no other test of this run publishes: isideload
    /// unpacks an IPA in the computer's temporary folder, by its name.
    pub fn new_version(&self) -> String {
        let version = format!("0.{}.{}", 100 + std::process::id() % 800, next());
        self.versions.lock().unwrap().push(version.clone());
        version
    }

    /// Publishes a new release of Cartouche on the fake GitHub, and gives
    /// its version.
    pub fn publish_cartouche(&self) -> String {
        let version = self.new_version();
        self.github.publish(&version, CartoucheIpa::new(&version).build());
        version
    }

    /// Cartouche's IPA with a symbolic link where isideload writes the
    /// certificate it signs with, to a file of the player's, whose path it
    /// gives. With zip 8, and without the check of decision 193, an install
    /// wrote the certificate over that file.
    pub fn ipa_with_a_link(&self, version: &str) -> (Vec<u8>, PathBuf) {
        let notes = self.dir.join(format!("notes-{}.txt", next()));
        std::fs::write(&notes, "the player's notes").expect("notes");
        let link = "Frameworks/SideStoreApp.framework/ALTCertificate.p12";
        let ipa = with_link(CartoucheIpa::new(version).build(), link, &notes.to_string_lossy());
        (ipa, notes)
    }

    /// Writes an IPA in this test's folder, under a name of its own.
    pub fn write_ipa(&self, name: &str, bytes: &[u8]) -> PathBuf {
        let path = self.dir.join(format!("{name}-{}.ipa", next()));
        std::fs::write(&path, bytes).expect("write IPA");
        path
    }

    /// The installer's own data folder.
    pub fn data_dir(&self) -> PathBuf {
        self.app.path().app_data_dir().expect("app data dir")
    }

    /// Every event of that name, in order.
    pub fn events(&self, name: &str) -> Vec<Value> {
        self.events
            .lock()
            .unwrap()
            .iter()
            .filter(|(n, _)| n == name)
            .map(|(_, payload)| payload.clone())
            .collect()
    }

    /// The steps of an operation as the window shows them: ("started",
    /// "download"), ("finished", "download")…, progress aside.
    pub fn steps(&self, operation: &str) -> Vec<(String, String)> {
        self.events(&format!("operation_{operation}"))
            .iter()
            .filter(|u| u["updateType"] != "progress")
            .map(|u| {
                (
                    u["updateType"].as_str().unwrap_or("").to_string(),
                    u["stepId"].as_str().unwrap_or("").to_string(),
                )
            })
            .collect()
    }

    /// The fraction done each "progress" of the step reported.
    pub fn progress(&self, operation: &str, step: &str) -> Vec<f64> {
        self.events(&format!("operation_{operation}"))
            .iter()
            .filter(|u| u["updateType"] == "progress" && u["stepId"] == step)
            .filter_map(|u| u["progress"].as_f64())
            .collect()
    }

    /// The error the operation's failed step shows.
    pub fn failure(&self, operation: &str) -> Option<(String, Value)> {
        self.events(&format!("operation_{operation}"))
            .iter()
            .find(|u| u["updateType"] == "failed")
            .map(|u| (u["stepId"].as_str().unwrap_or("").to_string(), u["extraDetails"].clone()))
    }

    /// Everything the fakes saw, for a test that fails to tell why.
    pub fn report(&self) -> String {
        let github = self.github.state();
        format!(
            "iPhone: {:#?}\nApple: {:#?}\nanisette: {:#?}\nother servers: {:#?}\nGitHub: {:#?} (refused: {:?})\nevents: {:#?}",
            self.iphone.log(),
            self.apple.log(),
            self.anisette.state().log,
            self.other_anisettes.iter().map(|a| a.state().log.clone()).collect::<Vec<_>>(),
            github.requests,
            github.refused,
            self.events.lock().unwrap(),
        )
    }
}

impl Drop for Harness {
    fn drop(&mut self) {
        self.close_store();
        if let Ok(dir) = self.app.path().app_data_dir() {
            let _ = std::fs::remove_dir_all(dir);
        }
        let temp = std::env::temp_dir();
        for version in self.versions.lock().unwrap().iter() {
            let _ = std::fs::remove_file(temp.join(format!("Cartouche-{version}.ipa")));
            let _ = std::fs::remove_dir_all(temp.join(format!("Cartouche-{version}.ipa_extracted")));
        }
        if let Ok(entries) = std::fs::read_dir(&self.dir) {
            for entry in entries.flatten() {
                let name = entry.file_name().to_string_lossy().to_string();
                let _ = std::fs::remove_dir_all(temp.join(format!("{name}_extracted")));
            }
        }
        let _ = std::fs::remove_dir_all(&self.dir);
    }
}

/// The error's type, as the window reads it to pick its suggestions.
pub fn error_type(error: &Value) -> &str {
    error["type"].as_str().unwrap_or("")
}

/// A plist from its bytes, XML or binary.
pub fn read_plist(bytes: &[u8]) -> plist::Dictionary {
    plist::from_bytes::<plist::Dictionary>(bytes).expect("a plist dictionary")
}

/// One more anisette server.
pub fn start_anisette() -> FakeAnisette {
    tauri::async_runtime::block_on(FakeAnisette::start())
}

/// The addresses of Settings' anisette servers, the chosen one first.
fn anisette_urls(chosen: &FakeAnisette, others: &[FakeAnisette]) -> Vec<String> {
    std::iter::once(chosen).chain(others).map(FakeAnisette::url).collect()
}

/// The installer's environment in the tests: the fakes, and nothing else,
/// and the key their GitHub signs Cartouche's releases with, under RULE.
/// The installer gives up on a GitHub quiet for SILENCE, and on a code after
/// CODE_WAIT when a test gives one.
fn environment(
    github: &FakeGithub,
    apple: &FakeApple,
    anisette_servers: Vec<String>,
    usbmuxd: std::net::SocketAddr,
    keyring_service: &str,
    rule: Rule,
    silence: Duration,
    code_wait: Option<Duration>,
) -> Environment {
    // GitHub through the fake, with the tests' authority only: nothing
    // leaves the computer.
    let http = reqwest::Client::builder()
        .proxy(reqwest::Proxy::all(github.proxy_url()).expect("proxy"))
        .tls_certs_only([reqwest::Certificate::from_der(&github.ca_der()).expect("certificate")]);
    let http = http_client(http, silence).expect("HTTP client");
    let mut environment = Environment::new(
        UsbmuxdAddr::TcpSocket(usbmuxd),
        http,
        Some(apple.proxy_url()),
        anisette_servers,
        keyring_service.to_string(),
        Settings { keys: vec![UPDATE_KEY.to_string()], rule },
    );
    if let Some(wait) = code_wait {
        environment.code_wait = wait;
    }
    environment
}

fn build(identifier: &str, environment: Environment) -> (tauri::App<MockRuntime>, WebviewWindow<MockRuntime>) {
    let mut context = mock_context(noop_assets());
    context.config_mut().identifier = identifier.to_string();
    context.package_info_mut().version = INSTALLER_VERSION.parse().expect("a version");
    let app = cartouche_installer_lib::configure(mock_builder(), environment)
        .build(context)
        .expect("installer");
    let window = tauri::WebviewWindowBuilder::new(&app, "main", Default::default())
        .build()
        .expect("window");
    (app, window)
}

/// Waits until `done` holds, for 20 s at most.
pub fn wait_until(what: &str, done: impl Fn() -> bool) {
    let start = std::time::Instant::now();
    while !done() {
        assert!(start.elapsed() < Duration::from_secs(20), "waited 20 s for {what}");
        std::thread::sleep(Duration::from_millis(20));
    }
}
