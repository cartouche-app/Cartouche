//! What the installer reaches outside itself, where it keeps its secrets,
//! and the key it checks Cartouche's releases with: the system's and this
//! build's in the app, fakes and the tests' own key in the tests
//! (tests/README.md).

use std::time::Duration;

use idevice::usbmuxd::UsbmuxdAddr;

use crate::{
    anisette,
    error::AppError,
    questions::TWO_FACTOR_TIMEOUT,
    update_signature::{self, Settings},
};

/// How long GitHub may take to be reached, then to send its next bytes.
/// Cartouche for Mac's signer waits as long for its own download
/// (builder/mac/signer/src/lib.rs).
const CONNECT_WAIT: Duration = Duration::from_secs(30);
pub const SILENCE: Duration = Duration::from_secs(60);

/// The client for Cartouche's source and IPA, which gives up on GitHub once
/// nothing has come for `silence`: a network that goes quiet and closes
/// nothing would otherwise leave the window at the same percentage for
/// good. A slow download goes on as long as its bytes come.
pub fn http_client(builder: reqwest::ClientBuilder, silence: Duration) -> reqwest::Result<reqwest::Client> {
    builder.connect_timeout(CONNECT_WAIT).read_timeout(silence).build()
}

pub struct Environment {
    /// usbmuxd, which reaches the iPhone: where USBMUXD_SOCKET_ADDRESS says,
    /// as idevice reads it, otherwise the system's. Listing the iPhones and
    /// connecting to one both go there.
    usbmuxd: Result<UsbmuxdAddr, String>,
    /// The client for Cartouche's source and IPA, on GitHub (http_client).
    pub http: reqwest::Client,
    /// The proxy isideload sends Apple's requests through: none in the app.
    pub apple_proxy: Option<String>,
    /// The anisette servers Settings offers, which a sign-in goes through
    /// when Apple refuses their machines (anisette.rs).
    pub anisette_servers: Vec<String>,
    /// How long a sign-in waits for the two-factor code: TWO_FACTOR_TIMEOUT
    /// (questions.rs), unless a test waits for that.
    pub code_wait: Duration,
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
            // It fails to build only as reqwest::Client::new() does, which
            // panics then.
            http: http_client(reqwest::Client::builder(), SILENCE).expect("HTTP client"),
            apple_proxy: None,
            anisette_servers: anisette::SERVERS.map(str::to_string).to_vec(),
            code_wait: TWO_FACTOR_TIMEOUT,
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
            code_wait: TWO_FACTOR_TIMEOUT,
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

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_app_gives_up_on_a_github_that_goes_quiet() {
        // The client says how long it waits in its Debug output alone. What
        // it does then is in tests/installer/download.rs.
        let client = format!("{:?}", Environment::system().http);
        assert!(client.contains(&format!("read_timeout: {SILENCE:?}")), "{client}");
    }
}
