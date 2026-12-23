//! Signing in to Apple with an anisette machine Apple takes: the Mac the
//! program says it is, the servers that make its machines, and another
//! machine when Apple refuses the one at hand (docs/decisions/245.md).
//!
//! A machine is an identifier and what Apple gave it when it was made
//! (`adi_pb`), which only the server that made it can use again. Since 22
//! December 2026, Apple refuses some of them at the sign-in's very first
//! request, before the password: its error -29004, "This action could not be
//! completed due to possible environment mismatch.". About one new machine
//! in two, whichever server made it and whichever Mac the program says it
//! is; a machine refused stays refused, one Apple took stays taken. So a
//! sign-in refused that way goes on by itself with another machine, from the
//! next server, and keeps the one Apple takes.
//!
//! Cartouche for Mac's helper signs in with this file too
//! (builder/mac/signer), and Cartouche's built-in SideStore does the same on
//! the iPhone: app/tests/test_sidestore_anisette.py keeps the Mac and the
//! servers the same, test_sidestore_refused_machine.py the number of
//! machines.

use std::{
    sync::{
        Arc, Mutex, MutexGuard, PoisonError,
        atomic::{AtomicBool, Ordering},
    },
    time::Duration,
};

use futures::future::{BoxFuture, FutureExt};
use isideload::{
    SideloadError,
    anisette::{
        AnisetteClientInfo, AnisetteDataGenerator,
        remote_v3::{ANISETTE_STATE_KEY, RemoteV3AnisetteProvider},
    },
    auth::apple_account::{AppleAccount, TwoFactorCallbackParams, TwoFactorCallbackResponse},
    util::storage::SideloadingStorage,
};
use rootcause::prelude::*;
use tokio::sync::RwLock;
use tracing::warn;

/// Apple's refusal of the machine a sign-in comes from.
pub const MACHINE_REFUSED: i64 = -29004;

/// How many machines a sign-in asks Apple with before it gives up, the one
/// it kept included: twice round the servers. With one in two refused, fewer
/// than one sign-in in a hundred gets that far.
pub const MACHINES: u32 = 8;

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
    pub async fn sign_in(
        &mut self,
        email: &str,
        password: &str,
        proxy: Option<String>,
        ask: CodeAsker,
    ) -> Result<AppleAccount, Report> {
        let mut servers = self.servers.clone();
        let mut at = 0;
        let mut trial = self.trial(&servers[at], self.kept.clone());
        let mut account =
            AppleAccount::builder(email).proxy_url(proxy).anisette_provider(trial.provider()?).build().await?;
        loop {
            match self.attempt(&mut account, &trial, password, &ask).await? {
                Attempt::SignedIn => return Ok(account),
                Attempt::MachineRefused(report) => {
                    self.refused += 1;
                    if self.refused == MACHINES {
                        return Err(report
                            .context(format!("Apple refused each of the {MACHINES} anisette machines of this sign-in"))
                            .into_dynamic());
                    }
                    warn!("Apple refused this anisette machine ({MACHINE_REFUSED}): the next server makes another.");
                    at = (at + 1) % servers.len();
                }
                Attempt::ServerFailed(report) => {
                    warn!("An anisette server gave no machine: on to the next.");
                    servers.remove(at);
                    if servers.is_empty() {
                        return Err(report);
                    }
                    at %= servers.len();
                }
            }
            trial = self.trial(&servers[at], None);
            account.anisette_generator = AnisetteDataGenerator::new(Arc::new(RwLock::new(trial.provider()?)));
        }
    }

    /// Signs in with TRIAL's machine. An error is one another machine would
    /// not change, and ends the sign-in.
    async fn attempt(
        &self,
        account: &mut AppleAccount,
        trial: &Trial,
        password: &str,
        ask: &CodeAsker,
    ) -> Result<Attempt, Report> {
        // The machine first, made if need be, with the headers it signs the
        // first request with, which isideload takes again below.
        let apple = account.grandslam_client.clone();
        let ready = tokio::time::timeout(self.server_wait, account.anisette_generator.get_anisette_data(apple))
            .await
            .unwrap_or_else(|_| Err(report!("The anisette server took over {} s", self.server_wait.as_secs())));
        if let Err(report) = ready {
            // The server the player chose is theirs to change: its failure is
            // told, unless Apple already refused one of its machines.
            let told = self.refused == 0 && trial.maker.server == self.chosen;
            let ends = told || apples_answer(&report);
            let report = report.context("Failed to get anisette data for login").into_dynamic();
            return if ends { Err(report) } else { Ok(Attempt::ServerFailed(report)) };
        }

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
            Ok(()) => trial.keep().map(|()| Attempt::SignedIn),
            Err(report) if apple_code(&report) == Some(MACHINE_REFUSED) && !code_asked.load(Ordering::Relaxed) => {
                Ok(Attempt::MachineRefused(report))
            }
            // A wrong password, Apple out of reach: the machine is not at
            // fault, and serves again.
            Err(report) => {
                if let Err(e) = trial.keep() {
                    warn!("The anisette machine is not kept: {e}");
                }
                Err(report)
            }
        }
    }

    fn trial(&self, server: &str, machine: Option<Vec<u8>>) -> Trial {
        Trial {
            maker: Maker { server: server.to_string(), chosen: self.chosen.clone() },
            storage: self.storage.clone(),
            machine: Arc::new(Mutex::new(Machine { state: machine, unsaved: false, kept: false })),
        }
    }
}

/// How the sign-in ended with one machine, when another may do better.
enum Attempt {
    SignedIn,
    /// Apple refused the machine, before the password.
    MachineRefused(Report),
    /// The server gave no machine, or no headers for the one it made.
    ServerFailed(Report),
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
/// same again (docs/decisions/134.md).
fn apples_answer(report: &Report) -> bool {
    let steps = report.to_string();
    ["provisioning request", "provisioning response missing"].iter().any(|step| steps.contains(step))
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
