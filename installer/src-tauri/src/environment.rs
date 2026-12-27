//! What the installer reaches outside itself, where it keeps its secrets,
//! and the key it checks Cartouche's releases with: the system's and this
//! build's in the app, fakes and the tests' own key in the tests
//! (tests/README.md).

use idevice::usbmuxd::UsbmuxdAddr;

use crate::{anisette, error::AppError, update_signature::{self, Settings}};

pub struct Environment {
    /// usbmuxd, which reaches the iPhone: where USBMUXD_SOCKET_ADDRESS says,
    /// as idevice reads it, otherwise the system's. Listing the iPhones and
    /// connecting to one both go there.
    usbmuxd: Result<UsbmuxdAddr, String>,
    /// The client for Cartouche's source and IPA, on GitHub.
    pub http: reqwest::Client,
    /// The proxy isideload sends Apple's requests through: none in the app.
    pub apple_proxy: Option<String>,
    /// The anisette servers Settings offers, which a sign-in goes through
    /// when Apple refuses their machines (anisette.rs).
    pub anisette_servers: Vec<String>,
    /// The keychain service the installer's entries are under.
    pub keyring_service: String,
    /// The public halves of the key that signs Cartouche's releases and of
    /// the backup key, and what to do with a release without a signature
    /// (update_signature.rs): in the app, those app/update-signing.env gave
    /// the build, and no other.
    pub update_signing: Settings,
}

impl Environment {
    pub fn system() -> Self {
        Environment {
            usbmuxd: UsbmuxdAddr::from_env_var().map_err(|e| e.to_string()),
            http: reqwest::Client::new(),
            apple_proxy: None,
            anisette_servers: anisette::SERVERS.map(str::to_string).to_vec(),
            keyring_service: crate::KEYRING_SERVICE.to_string(),
            update_signing: update_signature::settings(),
        }
    }

    /// For the tests: the fakes' addresses, and the key and the rule the
    /// releases of their GitHub are checked with (tests/README.md).
    pub fn new(
        usbmuxd: UsbmuxdAddr,
        http: reqwest::Client,
        apple_proxy: Option<String>,
        anisette_servers: Vec<String>,
        keyring_service: String,
        update_signing: Settings,
    ) -> Self {
        Environment {
            usbmuxd: Ok(usbmuxd),
            http,
            apple_proxy,
            anisette_servers,
            keyring_service,
            update_signing,
        }
    }

    pub fn usbmuxd(&self) -> Result<UsbmuxdAddr, AppError> {
        self.usbmuxd.clone().map_err(|e| {
            AppError::Usbmuxd("Invalid usbmuxd address from environment".into(), e)
        })
    }
}
