//! Cartouche for Mac's signer: renews Cartouche on the player's iPhone with
//! a new provisioning profile, as SideStore does on the iPhone, from the
//! Mac it is plugged in to, without signing or installing anything again
//! (README.md, decision 165); and, when a profile no longer opens it, its
//! certificate gone, installs the newest Cartouche over it with the same
//! team, which keeps its games and saves (reinstall.rs). The Mac keeps the
//! player's Apple session, never their password.
//!
//! It signs in as the Cartouche Installer does (installer/src-tauri), with
//! isideload and idevice, and is tested against the Installer's fakes.

/// The anisette machines of a sign-in, the Installer's own file
/// (docs/decisions/245.md).
#[path = "../../../../installer/src-tauri/src/anisette.rs"]
pub mod anisette;
pub mod error;
pub mod iphone;
pub mod profile;
pub mod protocol;
pub mod reinstall;
pub mod release;
pub mod renew;
/// Cartouche's repository on GitHub, the Installer's own file
/// (app/repository.env, docs/decisions/203.md).
#[path = "../../../../installer/src-tauri/src/repository.rs"]
pub mod repository;
pub mod rules;
pub mod session;
/// The signatures of the project's releases, the Installer's own file
/// (docs/update-signing.md).
#[path = "../../../../installer/src-tauri/src/update_signature.rs"]
pub mod update_signature;

use std::path::PathBuf;

use idevice::usbmuxd::UsbmuxdAddr;

pub use error::{Failure, Kind, Result, Stage};

/// Cartouche's identifier, before the team's is added at its signing.
pub const BUNDLE_ID: &str = "io.github.clabeuhtegrite.cartouche";
/// The app group SideStore and Cartouche share, the team's added
/// (isideload, for an app that carries SideStore).
pub const APP_GROUP: &str = "group.com.SideStore.SideStore";
/// The label of the signer's connections to the iPhone.
pub const PROVIDER_LABEL: &str = "cartouche-signer";

/// Picks rustls's cryptography, as the Installer does (ring is in the tree
/// too), and isideload's error reports. Once, before anything reaches
/// Apple; again is nothing.
pub fn init() {
    static ONCE: std::sync::Once = std::sync::Once::new();
    ONCE.call_once(|| {
        let _ = rustls::crypto::aws_lc_rs::default_provider().install_default();
        let _ = isideload::init();
    });
}

/// What the signer reaches, where it keeps its files, and the key it checks
/// Cartouche's releases with: the system's and this build's in the app, the
/// fakes' and the tests' own key in the tests.
#[derive(Clone, Debug)]
pub struct Environment {
    /// usbmuxd, which reaches the iPhone.
    pub usbmuxd: UsbmuxdAddr,
    /// The proxy isideload sends Apple's requests through: none in the app.
    pub apple_proxy: Option<String>,
    /// The anisette server a sign-in starts with, and those it goes through
    /// when Apple refuses their machines (anisette.rs).
    pub anisette_url: String,
    pub anisette_servers: Vec<String>,
    /// The client for Cartouche's source and IPA, on GitHub, for an install
    /// over Cartouche (release.rs).
    pub http: reqwest::Client,
    /// The signer's folder, readable by the player's account alone: the
    /// session (session.json) and isideload's files (the anisette machine).
    pub folder: PathBuf,
    /// The public halves of the key that signs Cartouche's releases and of
    /// the backup key, and what to do with a release without a signature
    /// (update_signature.rs): in the app, those app/update-signing.env gave
    /// the build, and no other.
    pub update_signing: update_signature::Settings,
}

/// The client for GitHub, which gives up on a connection that stalls
/// rather than wait for it: a download of Cartouche goes on as long as its
/// bytes come.
pub fn http_client(builder: reqwest::ClientBuilder) -> Result<reqwest::Client> {
    builder
        .connect_timeout(std::time::Duration::from_secs(30))
        .read_timeout(std::time::Duration::from_secs(60))
        .build()
        .map_err(|e| internal(format!("HTTP client: {e}")))
}

impl Environment {
    /// The Mac's usbmuxd, as idevice finds it (USBMUXD_SOCKET_ADDRESS, or
    /// /var/run/usbmuxd).
    pub fn system(folder: PathBuf, anisette_url: Option<String>) -> Result<Self> {
        let usbmuxd = UsbmuxdAddr::from_env_var()
            .map_err(|e| Failure::new(Kind::NoIphone, Stage::Iphone, format!("usbmuxd: {e}")))?;
        Ok(Environment {
            usbmuxd,
            apple_proxy: None,
            // As the Installer, until its player picks another.
            anisette_url: anisette_url.unwrap_or_else(|| anisette::SERVERS[0].to_string()),
            anisette_servers: anisette::SERVERS.map(str::to_string).to_vec(),
            http: http_client(reqwest::Client::builder())?,
            folder,
            update_signing: update_signature::settings(),
        })
    }

    pub fn session_file(&self) -> PathBuf {
        self.folder.join("session.json")
    }

    pub fn isideload_folder(&self) -> PathBuf {
        self.folder.join("isideload")
    }

    /// Makes the signer's folder, readable by the player's account alone.
    pub fn ensure_folder(&self) -> Result<()> {
        for folder in [&self.folder, &self.isideload_folder()] {
            std::fs::create_dir_all(folder).map_err(|e| internal(format!("{}: {e}", folder.display())))?;
            private(folder, 0o700)?;
        }
        Ok(())
    }
}

#[cfg(unix)]
pub(crate) fn private(path: &std::path::Path, mode: u32) -> Result<()> {
    use std::os::unix::fs::PermissionsExt;
    std::fs::set_permissions(path, std::fs::Permissions::from_mode(mode))
        .map_err(|e| internal(format!("{}: {e}", path.display())))
}

#[cfg(not(unix))]
pub(crate) fn private(_path: &std::path::Path, _mode: u32) -> Result<()> {
    Ok(())
}

/// A failure of the signer itself, or of the Mac it runs on.
pub fn internal(message: impl Into<String>) -> Failure {
    Failure::new(Kind::Internal, Stage::Session, message)
}
