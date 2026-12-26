//! Signing in to Apple with an anisette machine Apple takes: the Mac and the
//! app the program says it is, the servers that make its machines, and other
//! machines when Apple refuses the one at hand (docs/decisions/245.md, 248.md
//! and 249.md).
//!
//! A machine is an identifier and what Apple gave it when it was made
//! (`adi_pb`), which only the server that made it can use again. Since 22
//! December 2026, Apple refuses some of them at the sign-in's very first
//! request, before the password: its error -29004, "This action could not be
//! completed due to possible environment mismatch.". One new machine in two
//! until the 24th, thirteen in fourteen on the 25th, thirty-one in thirty-two
//! on the 26th, whichever server made it and whichever Mac the program says
//! it is; a machine refused stays refused, one Apple took stays taken. So a
//! sign-in refused that way goes on by itself with other machines, which
//! every server then makes at the same time, and keeps the one Apple takes.
//!
//! Apple's sign-in server also answers now and then, to any request, that it
//! cannot for now (HTTP 503): the program asks it the same again.
//!
//! Cartouche for Mac's helper signs in with this file too
//! (builder/mac/signer), and Cartouche's built-in SideStore does the same on
//! the iPhone: app/tests/test_sidestore_anisette.py keeps the Mac, the app
//! and the servers the same, test_sidestore_refused_machine.py the number of
//! machines.

use std::{
    collections::VecDeque,
    sync::{
        Arc, Mutex, MutexGuard, PoisonError,
        atomic::{AtomicBool, Ordering},
    },
    time::Duration,
};

use futures::future::{BoxFuture, FutureExt};
use http::Extensions;
use isideload::{
    SideloadError,
    anisette::{
        AnisetteClientInfo, AnisetteDataGenerator,
        remote_v3::{ANISETTE_STATE_KEY, RemoteV3AnisetteProvider},
    },
    auth::{
        apple_account::{AppleAccount, TwoFactorCallbackParams, TwoFactorCallbackResponse},
        grandslam::GrandSlam,
    },
    util::storage::SideloadingStorage,
};
use reqwest::{Body, Request, Response, header::HeaderValue};
use reqwest_middleware::{ClientBuilder, Next};
use rootcause::prelude::*;
use tokio::{sync::RwLock, task::JoinSet};
use tracing::warn;

/// Apple's refusal of the machine a sign-in comes from.
pub const MACHINE_REFUSED: i64 = -29004;

/// How many machines a sign-in asks Apple with before it gives up, the one
/// it kept included. With thirty-one in thirty-two refused, as on 26 December
/// 2026, fewer than one sign-in in a hundred gets that far.
pub const MACHINES: u32 = 200;

/// The app the program says it is, on every request to Apple's sign-in
/// server.
const APP: &str = "Xcode";

/// The servers that make the machines, as the Installer's Settings lists
/// them (Settings.tsx): the first is the one it starts with.
pub const SERVERS: [&str; 4] = [
    "https://mac-ani.jkcoxson.com",
    "https://ani.iloader.app",
    "https://new.ani.sidestore.io",
    "https://ani3.stikstore.app",
];

/// How long a server has to give a machine and the headers it signs a request
/// with, which takes a second or two.
const SERVER_WAIT: Duration = Duration::from_secs(30);

/// How long the program waits before each time it asks Apple's sign-in server
/// the same again, when that server answers that it cannot for now.
pub const PAUSES: [Duration; 4] =
    [Duration::from_millis(500), Duration::from_secs(1), Duration::from_secs(2), Duration::from_secs(4)];

/// Asks the player for the two-factor code.
pub type CodeAsker =
    Arc<dyn Fn(TwoFactorCallbackParams) -> BoxFuture<'static, Result<TwoFactorCallbackResponse, Report>> + Send + Sync>;

/// The Mac the program says it is, on every request to Apple.
fn client_info() -> AnisetteClientInfo {
    AnisetteClientInfo {
        // GrandSlam expects the "Mac OS X" OS label, even for current versions.
        client_info: "<Mac15,7> <Mac OS X;27.0;26A5378j> <com.apple.AuthKit/1 (com.apple.akd/1.0)>".to_string(),
        user_agent: "akd/1.0 CFNetwork/811.5.4".to_string(),
    }
}

/// The account EMAIL, to sign in with or to go on with, on PROVIDER's
/// machine: each of its requests to Apple's sign-in server names the app, and
/// goes again while that server cannot answer. PROXY is where isideload sends
/// Apple's requests, if not straight to Apple.
pub async fn account(
    email: &str,
    proxy: Option<String>,
    provider: RemoteV3AnisetteProvider,
) -> Result<AppleAccount, Report> {
    let mut account = AppleAccount::builder(email).proxy_url(proxy).anisette_provider(provider).build().await?;
    let apple = Arc::get_mut(&mut account.grandslam_client).ok_or_else(|| report!("Apple's client is in use"))?;
    apple.client = ClientBuilder::from_client(apple.client.clone()).with(ask_apple).build();
    Ok(account)
}

/// Sends a REQUEST to Apple. One to its sign-in server names the app, and
/// goes again after each of the PAUSES as long as that server answers that it
/// cannot for now (HTTP 5xx), which ended 66 sign-ins of Cartouche on the
/// iPhone from 19 to 21 December 2026 (docs/decisions/249.md).
fn ask_apple<'a>(
    mut request: Request,
    extensions: &'a mut Extensions,
    next: Next<'a>,
) -> BoxFuture<'a, reqwest_middleware::Result<Response>> {
    // In the whole address: a proxy has Apple's in its query.
    if !request.url().as_str().contains("gsa.apple.com") {
        return next.run(request, extensions);
    }
    name_the_app(&mut request);
    async move {
        for pause in PAUSES {
            let Some(same) = request.try_clone() else { break };
            let answer = next.clone().run(same, extensions).await?;
            if !answer.status().is_server_error() {
                return Ok(answer);
            }
            warn!("Apple's sign-in server cannot answer for now ({}): asking it again.", answer.status());
            tokio::time::sleep(pause).await;
        }
        next.run(request, extensions).await
    }
    .boxed()
}

/// Names the app in a REQUEST to Apple's sign-in server, which isideload does
/// not: in a header, and in what a sign-in's own requests say of the client
/// (`cpd`). Since 25 December 2026, Apple refuses a sign-in's first request
/// without it, before it looks at the machine, the account or the password:
/// its error -20970, "Your account information was entered incorrectly."
/// (docs/decisions/248.md).
fn name_the_app(request: &mut Request) {
    request.headers_mut().insert("X-Apple-Client-App-Name", HeaderValue::from_static(APP));
    if let Some(named) = request.body().and_then(Body::as_bytes).and_then(with_the_app) {
        *request.body_mut() = Some(named.into());
    }
}

/// BODY with the app's name in its `cpd`, if it has one.
fn with_the_app(body: &[u8]) -> Option<Vec<u8>> {
    let mut body: plist::Dictionary = plist::from_bytes(body).ok()?;
    let request = body.get_mut("Request")?.as_dictionary_mut()?;
    request.get_mut("cpd")?.as_dictionary_mut()?.insert("capp".into(), APP.into());
    let mut named = Vec::new();
    plist::to_writer_xml(&mut named, &body).ok()?;
    Some(named)
}

/// The machines a program signs in with: the one it kept, then new ones.
pub struct Machines {
    /// The server the player chose, or the program for them.
    chosen: String,
    /// The servers to ask, in order, the one that made the kept machine first.
    servers: Vec<String>,
    storage: Arc<dyn SideloadingStorage>,
    /// The machine kept in `storage`, as isideload wrote it.
    kept: Option<Vec<u8>>,
    /// How long a server has to give what a sign-in needs of it.
    pub server_wait: Duration,
    /// How many machines Apple refused in the sign-in.
    pub refused: u32,
}

impl Machines {
    /// CHOSEN is the server to start with, by its address or its name. When
    /// it is one of SERVERS, the others come after it, in their order. One of
    /// the player's own makes every machine: no other server is asked.
    pub fn new(chosen: &str, servers: &[String], storage: Box<dyn SideloadingStorage>) -> Self {
        let chosen = if chosen.starts_with("http") { chosen.to_string() } else { format!("https://{chosen}") };
        let mut servers = if servers.contains(&chosen) { servers.to_vec() } else { vec![chosen.clone()] };
        let kept = storage.retrieve_data(ANISETTE_STATE_KEY).ok().flatten();
        let place = |server: &str| servers.iter().position(|s| s == server);
        // Unless the player chose another server since.
        let maker = kept.as_deref().and_then(Maker::of).filter(|maker| maker.chosen == chosen);
        let first = maker.and_then(|maker| place(&maker.server)).or_else(|| place(&chosen));
        servers.rotate_left(first.unwrap_or(0));
        Machines { chosen, servers, storage: Arc::from(storage), kept, server_wait: SERVER_WAIT, refused: 0 }
    }

    /// The kept machine, or a new one kept at once: for what follows a
    /// sign-in, which goes on with its machine.
    pub fn provider(&self) -> Result<RemoteV3AnisetteProvider, Report> {
        let trial = self.trial(&self.servers[0], self.kept.clone());
        trial.keep()?;
        trial.provider()
    }

    /// Signs in to Apple with PASSWORD and, when Apple asks for one, the code
    /// ASK gives. PROXY is where isideload sends Apple's requests, if not
    /// straight to Apple.
    ///
    /// Once Apple refuses a machine, each server makes one, all at the same
    /// time, then its next as Apple refuses that one too. The sign-in tries
    /// them one after the other, as they come: never two at once, whichever
    /// ends well.
    pub async fn sign_in(
        &mut self,
        email: &str,
        password: &str,
        proxy: Option<String>,
        ask: CodeAsker,
    ) -> Result<AppleAccount, Report> {
        let first = self.trial(&self.servers[0], self.kept.clone());
        let mut account = account(email, proxy, first.provider()?).await?;
        let apple = account.grandslam_client.clone();
        // What a server is making when the sign-in ends goes with this set.
        let mut making = JoinSet::new();
        making.spawn(first.make(apple.clone(), self.server_wait));
        // The servers that make none, the next to ask first.
        let mut free = VecDeque::from(self.servers[1..].to_vec());
        // Those that gave none the last time they were asked.
        let mut failing = Vec::new();
        let mut failure = report!("No anisette server gave a machine");
        while let Some(made) = making.join_next().await {
            let (trial, made) = made?;
            let server = trial.maker.server.clone();
            match made {
                Ok(generator) => {
                    account.anisette_generator = generator;
                    let Some(refusal) = attempt(&mut account, &trial, password, &ask).await? else {
                        return Ok(account);
                    };
                    self.refused += 1;
                    if self.refused == MACHINES {
                        return Err(refusal
                            .context(format!("Apple refused each of the {MACHINES} anisette machines of this sign-in"))
                            .into_dynamic());
                    }
                    warn!("Apple refused this anisette machine ({MACHINE_REFUSED}): on to others.");
                    failing.retain(|failed| *failed != server);
                    free.push_back(server);
                }
                // The server the player chose is theirs to change: its
                // failure is told, unless Apple already refused a machine.
                Err(report) if (self.refused == 0 && server == self.chosen) || apples_answer(&report) => {
                    return Err(report);
                }
                Err(report) => {
                    warn!("An anisette server gave no machine: on to the others.");
                    // Once more, should it only have been a hiccup.
                    if !failing.contains(&server) {
                        failing.push(server.clone());
                        free.push_back(server);
                    }
                    failure = report;
                }
            }
            // One at a time while Apple refused none, as it did before.
            while (self.refused > 0 || making.is_empty())
                && self.refused + (making.len() as u32) < MACHINES
                && let Some(server) = free.pop_front()
            {
                making.spawn(self.trial(&server, None).make(apple.clone(), self.server_wait));
            }
        }
        Err(failure)
    }

    fn trial(&self, server: &str, machine: Option<Vec<u8>>) -> Trial {
        Trial {
            maker: Maker { server: server.to_string(), chosen: self.chosen.clone() },
            storage: self.storage.clone(),
            machine: Arc::new(Mutex::new(Machine { state: machine, unsaved: false, kept: false })),
        }
    }
}

/// Signs in ACCOUNT with TRIAL's machine, whose headers it has. Apple's
/// refusal of that machine, before the password, when another may do better;
/// an error is one another machine would not change, and ends the sign-in.
async fn attempt(
    account: &mut AppleAccount,
    trial: &Trial,
    password: &str,
    ask: &CodeAsker,
) -> Result<Option<Report>, Report> {
    let code_asked = Arc::new(AtomicBool::new(false));
    let ask_code = {
        let (code_asked, trial, ask) = (code_asked.clone(), trial.clone(), ask.clone());
        move |params: TwoFactorCallbackParams| {
            // Apple took the machine, and trusts it once the code is typed.
            code_asked.store(true, Ordering::Relaxed);
            match trial.keep() {
                Ok(()) => ask(params),
                Err(report) => async { Err(report) }.boxed(),
            }
        }
    };
    match account.login(password, ask_code).await {
        Ok(()) => trial.keep().map(|()| None),
        Err(report) if apple_code(&report) == Some(MACHINE_REFUSED) && !code_asked.load(Ordering::Relaxed) => {
            Ok(Some(report))
        }
        // A wrong password, Apple out of reach: the machine is not at fault,
        // and serves again.
        Err(report) => {
            if let Err(e) = trial.keep() {
                warn!("The anisette machine is not kept: {e}");
            }
            Err(report)
        }
    }
}

/// Apple's code, when REPORT is its answer to a sign-in.
pub fn apple_code(report: &Report) -> Option<i64> {
    report.iter_reports().find_map(|step| match step.downcast_current_context::<SideloadError>() {
        Some(&SideloadError::AuthWithMessage(code, _)) => Some(code),
        _ => None,
    })
}

/// Whether a machine could not be made because of Apple, which the server
/// has the program ask for it: another server would only have it ask the
/// same again (docs/decisions/134.md). Not when Apple's own server could not
/// answer for now: it may answer for the next machine.
fn apples_answer(report: &Report) -> bool {
    let steps = report.to_string();
    let apples = ["provisioning request", "provisioning response missing"].iter().any(|step| steps.contains(step));
    apples && !cannot_for_now(report)
}

/// Whether REPORT is Apple's answer that its server cannot for now (HTTP 5xx).
fn cannot_for_now(report: &Report) -> bool {
    report.iter_reports().any(|step| {
        let status = step.downcast_current_context::<reqwest::Error>().and_then(reqwest::Error::status);
        status.is_some_and(|status| status.is_server_error())
    })
}

/// Which server made a machine, for the next sign-in to ask that one.
#[derive(Clone)]
struct Maker {
    server: String,
    /// The one that was chosen then.
    chosen: String,
}

impl Maker {
    /// The keys it is kept under in the machine's own state, which isideload
    /// reads past.
    const SERVER: &str = "cartouche_server";
    const CHOSEN: &str = "cartouche_chosen_server";

    fn of(machine: &[u8]) -> Option<Maker> {
        let state: plist::Dictionary = plist::from_bytes(machine).ok()?;
        let text = |key: &str| state.get(key).and_then(|value| value.as_string()).map(str::to_string);
        Some(Maker { server: text(Self::SERVER)?, chosen: text(Self::CHOSEN)? })
    }

    /// MACHINE as it is kept: with its maker, unless that is the chosen one,
    /// which goes without saying.
    fn signed(&self, machine: &[u8]) -> Vec<u8> {
        let mut signed = Vec::new();
        if self.server != self.chosen
            && let Ok(mut state) = plist::from_bytes::<plist::Dictionary>(machine)
        {
            state.insert(Self::SERVER.into(), self.server.clone().into());
            state.insert(Self::CHOSEN.into(), self.chosen.clone().into());
            if plist::to_writer_xml(&mut signed, &state).is_ok() {
                return signed;
            }
        }
        machine.to_vec()
    }
}

/// A machine as isideload reads and writes it during a sign-in: in memory
/// until Apple takes it, then where it is kept. One Apple refuses leaves the
/// kept one, and the session it was made for, as they were.
#[derive(Clone)]
struct Trial {
    maker: Maker,
    storage: Arc<dyn SideloadingStorage>,
    machine: Arc<Mutex<Machine>>,
}

struct Machine {
    state: Option<Vec<u8>>,
    /// Whether isideload wrote it since it was last kept.
    unsaved: bool,
    kept: bool,
}

impl Trial {
    fn provider(&self) -> Result<RemoteV3AnisetteProvider, Report> {
        Ok(RemoteV3AnisetteProvider::new(&self.maker.server, Box::new(self.clone()), "0".to_string())?
            .set_client_info_override(Some(client_info())))
    }

    /// Has its server make the machine, if need be, within WAIT, and give the
    /// headers it signs the sign-in's first request with.
    async fn make(self, apple: Arc<GrandSlam>, wait: Duration) -> (Trial, Result<AnisetteDataGenerator, Report>) {
        let made = async {
            let mut generator = AnisetteDataGenerator::new(Arc::new(RwLock::new(self.provider()?)));
            tokio::time::timeout(wait, generator.get_anisette_data(apple))
                .await
                .unwrap_or_else(|_| Err(report!("The anisette server took over {} s", wait.as_secs())))?;
            Ok(generator)
        }
        .await
        .map_err(|report: Report| report.context("Failed to get anisette data for login").into_dynamic());
        (self, made)
    }

    /// From now on, the machine is the one kept.
    fn keep(&self) -> Result<(), Report> {
        let mut machine = self.machine();
        machine.kept = true;
        self.save(&mut machine)
    }

    fn save(&self, machine: &mut Machine) -> Result<(), Report> {
        if let Some(state) = &machine.state
            && machine.unsaved
        {
            self.storage.store_data(ANISETTE_STATE_KEY, &self.maker.signed(state))?;
            machine.unsaved = false;
        }
        Ok(())
    }

    fn machine(&self) -> MutexGuard<'_, Machine> {
        self.machine.lock().unwrap_or_else(PoisonError::into_inner)
    }
}

/// isideload keeps nothing else there but the machine, as data.
impl SideloadingStorage for Trial {
    fn store_data(&self, key: &str, value: &[u8]) -> Result<(), Report> {
        if key != ANISETTE_STATE_KEY {
            return self.storage.store_data(key, value);
        }
        let mut machine = self.machine();
        machine.state = Some(value.to_vec());
        machine.unsaved = true;
        if machine.kept { self.save(&mut machine) } else { Ok(()) }
    }

    fn retrieve_data(&self, key: &str) -> Result<Option<Vec<u8>>, Report> {
        if key == ANISETTE_STATE_KEY { Ok(self.machine().state.clone()) } else { self.storage.retrieve_data(key) }
    }

    fn store(&self, key: &str, value: &str) -> Result<(), Report> {
        self.storage.store(key, value)
    }

    fn retrieve(&self, key: &str) -> Result<Option<String>, Report> {
        self.storage.retrieve(key)
    }
}

#[cfg(test)]
mod tests {
    use isideload::util::storage::InMemoryStorage;

    use super::*;

    fn presets() -> Vec<String> {
        SERVERS.map(str::to_string).to_vec()
    }

    /// The servers a sign-in asks with CHOSEN in Settings, after the machine
    /// MADE_BY made while MADE_FOR was chosen.
    fn asked(chosen: &str, made: Option<(&str, &str)>) -> Vec<String> {
        let storage = InMemoryStorage::new();
        if let Some((server, chosen)) = made {
            let maker = Maker { server: server.into(), chosen: chosen.into() };
            let mut state = Vec::new();
            plist::to_writer_xml(&mut state, &plist::Dictionary::new()).unwrap();
            storage.store_data(ANISETTE_STATE_KEY, &maker.signed(&state)).unwrap();
        }
        Machines::new(chosen, &presets(), Box::new(storage)).servers
    }

    /// Settings gives a server by its name, and lists the same ones.
    #[test]
    fn its_servers_are_those_of_settings() {
        let settings = include_str!("../../src/pages/Settings.tsx");
        let start = settings.find("\nlet anisetteServers = [").expect("Settings' anisette servers");
        let end = start + settings[start..].find("\n];").expect("their end");
        let listed: Vec<String> = settings[start..end]
            .lines()
            .filter_map(|line| line.trim().strip_prefix("[\"")?.split('"').next())
            .map(|name| format!("https://{name}"))
            .collect();
        assert_eq!(listed, SERVERS);
    }

    #[test]
    fn asks_the_chosen_server_then_the_others_in_their_order() {
        let [jkcoxson, iloader, sidestore, stikstore] = SERVERS;
        assert_eq!(asked("mac-ani.jkcoxson.com", None), SERVERS);
        assert_eq!(asked("new.ani.sidestore.io", None), [sidestore, stikstore, jkcoxson, iloader]);
        assert_eq!(asked(iloader, None), [iloader, sidestore, stikstore, jkcoxson]);
    }

    #[test]
    fn asks_a_server_of_the_players_own_alone() {
        assert_eq!(asked("ani.example.com", None), ["https://ani.example.com"]);
        assert_eq!(asked("http://192.0.2.7:6969", None), ["http://192.0.2.7:6969"]);
    }

    #[test]
    fn starts_with_the_server_that_made_the_kept_machine() {
        let [jkcoxson, iloader, sidestore, stikstore] = SERVERS;
        assert_eq!(asked(jkcoxson, Some((sidestore, jkcoxson))), [sidestore, stikstore, jkcoxson, iloader]);
        // Until the player chooses another server.
        assert_eq!(asked(iloader, Some((sidestore, jkcoxson))), [iloader, sidestore, stikstore, jkcoxson]);
        assert_eq!(asked("ani.example.com", Some((sidestore, jkcoxson))), ["https://ani.example.com"]);
        // Or once the project no longer lists it.
        assert_eq!(asked(jkcoxson, Some(("https://ani.example.com", jkcoxson))), SERVERS);
    }
}
