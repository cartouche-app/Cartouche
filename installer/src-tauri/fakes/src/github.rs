//! GitHub as the installer reaches it: Cartouche's source on
//! raw.githubusercontent.com, and its IPA from the releases on github.com,
//! which redirect to the asset's host, both under the project's repository
//! (app/repository.env, docs/decisions/203.md). The source gives the IPA
//! under the address the repository moved from, as the Release workflow
//! writes it while copies that take no other are out there: this fake does
//! not answer there, so that a test fails if the installer goes to it.
//!
//! The installer's HTTP client goes through this fake as an HTTPS proxy:
//! it asks to CONNECT to a GitHub host, then speaks TLS to it, and the fake
//! answers with certificates of the tests' own authority. The URLs stay the
//! installer's own, checks of their addresses included.
//!
//! Each release carries its IPA's signature in the source, as the Release
//! workflow signs it (docs/update-signing.md), with the tests' own key,
//! RFC 8032's first test key, which app/update-signing-vectors.json gives:
//! the tests check it with that key (UPDATE_KEY) and the rule
//! app/update-signing.env gives the build, so that they pass under either
//! rule. No build for a player has that key: they take the project's from
//! app/update-signing.env alone.
//!
//! GitHub's API, on api.github.com, lists the releases of the project that a
//! test gives it, the newest first, a page at a time: the Installer's own,
//! which its window looks for (publish_installer), and any other. Their
//! files are on github.com, as Cartouche's IPA is.

use std::{
    collections::HashMap,
    net::SocketAddr,
    sync::{Arc, Mutex, MutexGuard},
};

use base64::{Engine, prelude::BASE64_STANDARD};
use ed25519_dalek::Signer;
use sha2::Digest;
use tokio::{
    io::{AsyncReadExt, AsyncWrite, AsyncWriteExt, BufReader},
    net::{TcpListener, TcpStream},
};
use tokio_rustls::TlsAcceptor;

use crate::{
    http::{self, Request, Response},
    tls::TestCa,
};

pub const SOURCE_PATH: &str = "/cartouche-app/Cartouche/main/app/sidestore-source.json";
/// The project's releases' files, before <tag>/<name>.
const DOWNLOAD_PATH: &str = "/cartouche-app/Cartouche/releases/download/";
/// Cartouche's own, before <version>/<name>.
const RELEASES_PATH: &str = "/cartouche-app/Cartouche/releases/download/v";
/// The project's releases, as the API lists them.
pub const API_PATH: &str = "/repos/cartouche-app/Cartouche/releases";
/// Where github.com sends whoever downloads a file of a release the API
/// lists, before <tag>/<name>.
const ASSETS_PATH: &str = "/github-production-release-asset/2/";
pub const BUNDLE_ID: &str = "io.github.clabeuhtegrite.cartouche";
const HOSTS: [&str; 4] =
    ["raw.githubusercontent.com", "github.com", "release-assets.githubusercontent.com", "api.github.com"];

/// The private half of the key this fake signs its releases with: RFC
/// 8032's first test key, whose public half app/update-signing-vectors.json
/// gives. Anyone has it: never the project's.
pub const UPDATE_SEED: [u8; 32] = [
    0x9d, 0x61, 0xb1, 0x9d, 0xef, 0xfd, 0x5a, 0x60, 0xba, 0x84, 0x4a, 0xf4, 0x92, 0xec, 0x2c, 0xc4, 0x44, 0x49,
    0xc5, 0x69, 0x7b, 0x32, 0x69, 0x19, 0x70, 0x3b, 0xac, 0x03, 0x1c, 0xae, 0x7f, 0x60,
];
/// Its public half, in base64, as app/update-signing.env gives the
/// project's: what the tests check the releases with.
pub const UPDATE_KEY: &str = "11qYAYKxCrfVS/7TyWQHOg7hcvPapiMlrwIaaPcHURo=";

#[derive(Clone, Debug)]
pub struct Release {
    pub version: String,
    pub ipa: Vec<u8>,
    /// Its IPA's signature, in base64, as the source gives it; None for a
    /// release published without one, as before decision 191.
    pub signature: Option<String>,
}

#[derive(Debug, Default)]
pub struct GithubState {
    releases: Vec<Release>,
    /// Replaces the source the releases make, when set.
    pub source_override: Option<String>,
    /// HTTP status of the source, 200 unless a test says otherwise.
    pub source_status: Option<u16>,
    /// HTTP status of the IPA's download.
    pub asset_status: Option<u16>,
    /// Serves only this many bytes of the IPA, then closes.
    pub asset_truncate: Option<usize>,
    /// Serves only this many bytes of the IPA, then goes quiet, as a
    /// network that stops carrying anything and closes nothing.
    pub asset_silence: Option<usize>,
    /// The source is asked for and never comes, nor anything else.
    pub source_silence: bool,
    /// Serves these bytes in place of the IPA (same size, other content).
    pub asset_replace: Option<Vec<u8>>,
    /// The releases the API lists, the newest first, each as GitHub gives
    /// it, for a test to change.
    pub listed: Vec<serde_json::Value>,
    /// Their files, by <tag>/<name>.
    pub files: HashMap<String, Vec<u8>>,
    /// HTTP status of the API, 200 unless a test says otherwise.
    pub api_status: Option<u16>,
    /// Every request, as "host path".
    pub requests: Vec<String>,
    /// CONNECTs to hosts other than GitHub's, refused.
    pub refused: Vec<String>,
}

struct Shared {
    addr: SocketAddr,
    tls: TlsAcceptor,
    ca: TestCa,
    state: Mutex<GithubState>,
}

#[derive(Clone)]
pub struct FakeGithub(Arc<Shared>);

impl FakeGithub {
    pub async fn start() -> Self {
        let listener = TcpListener::bind("127.0.0.1:0").await.expect("bind fake GitHub");
        let ca = TestCa::new();
        let tls = TlsAcceptor::from(ca.server(&HOSTS));
        let github = FakeGithub(Arc::new(Shared {
            addr: listener.local_addr().expect("address"),
            tls,
            ca,
            state: Mutex::new(GithubState::default()),
        }));
        let server = github.clone();
        tokio::spawn(async move {
            loop {
                let Ok((stream, _)) = listener.accept().await else { break };
                let _ = stream.set_nodelay(true);
                let github = server.clone();
                tokio::spawn(async move {
                    let _ = github.tunnel(stream).await;
                });
            }
        });
        github
    }

    /// The proxy the installer's HTTP client goes through.
    pub fn proxy_url(&self) -> String {
        format!("http://{}", self.0.addr)
    }

    /// The certificate (DER) the client trusts for GitHub in the tests.
    pub fn ca_der(&self) -> Vec<u8> {
        self.0.ca.cert_der.clone()
    }

    pub fn state(&self) -> MutexGuard<'_, GithubState> {
        self.0.state.lock().unwrap_or_else(|e| e.into_inner())
    }

    /// Publishes a release of Cartouche with this IPA, signed as the release
    /// workflow signs it, with the tests' key.
    pub fn publish(&self, version: &str, ipa: Vec<u8>) {
        let signature = Self::signature(&format!("Cartouche-{version}.ipa"), &ipa, &UPDATE_SEED);
        self.publish_signed(version, ipa, Some(signature));
    }

    /// Publishes a release of Cartouche with this IPA and SIGNATURE in the
    /// source: none, or one another key made.
    pub fn publish_signed(&self, version: &str, ipa: Vec<u8>, signature: Option<String>) {
        self.state().releases.push(Release { version: version.to_string(), ipa, signature });
    }

    /// Publishes a release of the Installer as its workflow does: the Mac's
    /// disk image and Windows' setup, each with its signature by the tests'
    /// key. It comes first in what the API lists.
    pub fn publish_installer(&self, version: &str) {
        let files: Vec<(String, Vec<u8>)> = ["Mac.dmg", "Windows.exe"]
            .into_iter()
            .flat_map(|system| {
                let name = format!("Cartouche-Installer-{version}-{system}");
                let file = format!("the Installer {version}, {system}").into_bytes();
                let signature = Self::signature(&name, &file, &UPDATE_SEED) + "\n";
                [(name.clone(), file), (name + ".sig", signature.into_bytes())]
            })
            .collect();
        self.list(&format!("installer-v{version}"), files);
    }

    /// Lists a release of the project's under TAG, with FILES, by their
    /// names, before those the API lists already.
    pub fn list(&self, tag: &str, files: Vec<(String, Vec<u8>)>) {
        let mut state = self.state();
        let assets: Vec<serde_json::Value> = files
            .into_iter()
            .map(|(name, file)| {
                let asset = serde_json::json!({
                    "name": name,
                    "state": "uploaded",
                    "size": file.len(),
                    "digest": format!("sha256:{}", hex::encode(sha2::Sha256::digest(&file))),
                    "browser_download_url": format!("https://github.com{DOWNLOAD_PATH}{tag}/{name}"),
                });
                state.files.insert(format!("{tag}/{name}"), file);
                asset
            })
            .collect();
        state.listed.insert(
            0,
            serde_json::json!({
                "tag_name": tag,
                "name": tag,
                "draft": false,
                "prerelease": false,
                "html_url": format!("https://github.com/cartouche-app/Cartouche/releases/tag/{tag}"),
                "body": "What changed.",
                "assets": assets,
            }),
        );
    }

    /// The signature of DATA published as NAME, by the key whose private
    /// half is SEED, in base64: what update_signing.py signs, the file's
    /// name and its SHA-256 (docs/update-signing.md).
    pub fn signature(name: &str, data: &[u8], seed: &[u8; 32]) -> String {
        let message = format!("Cartouche signed file 1\n{name}\n{}\n", hex::encode(sha2::Sha256::digest(data)));
        let key = ed25519_dalek::SigningKey::from_bytes(seed);
        BASE64_STANDARD.encode(key.sign(message.as_bytes()).to_bytes())
    }

    /// The IPA's address as the source gives it, under the repository's
    /// former owner.
    pub fn download_url(version: &str) -> String {
        format!("https://github.com/clabeuhtegrite/Cartouche/releases/download/v{version}/Cartouche-{version}.ipa")
    }

    /// The same IPA at the project's address, where the installer
    /// downloads it from.
    pub fn project_download_url(version: &str) -> String {
        format!("https://github.com{RELEASES_PATH}{version}/Cartouche-{version}.ipa")
    }

    /// The source as the release workflow writes it, for the releases
    /// published so far.
    pub fn source(&self) -> String {
        let state = self.state();
        if let Some(source) = &state.source_override {
            return source.clone();
        }
        let versions: Vec<serde_json::Value> = state
            .releases
            .iter()
            .rev()
            .map(|r| {
                let mut release = serde_json::json!({
                    "version": r.version,
                    "date": "2026-11-12T10:00:00Z",
                    "downloadURL": Self::download_url(&r.version),
                    "size": r.ipa.len(),
                    "sha256": hex::encode(sha2::Sha256::digest(&r.ipa)),
                    "localizedDescription": format!("Cartouche {}", r.version),
                    "minOSVersion": "26.0"
                });
                if let Some(signature) = &r.signature {
                    release["signature"] = signature.clone().into();
                }
                release
            })
            .collect();
        serde_json::json!({
            "name": "Cartouche",
            "identifier": "io.github.clabeuhtegrite.cartouche.source",
            "apps": [{
                "name": "Cartouche",
                "bundleIdentifier": BUNDLE_ID,
                "developerName": "Cartouche",
                "versions": versions
            }],
            "news": []
        })
        .to_string()
    }

    async fn tunnel(&self, stream: TcpStream) -> std::io::Result<()> {
        let mut reader = BufReader::new(stream);
        let Some(connect) = http::read_request(&mut reader).await? else {
            return Ok(());
        };
        let host = connect.target.split(':').next().unwrap_or("").to_string();
        if connect.method != "CONNECT" || !HOSTS.contains(&host.as_str()) || !connect.target.ends_with(":443") {
            self.state().refused.push(connect.target.clone());
            let mut stream = reader.into_inner();
            stream.write_all(b"HTTP/1.1 403 Forbidden\r\nContent-Length: 0\r\n\r\n").await?;
            return Ok(());
        }
        let mut stream = reader.into_inner();
        stream.write_all(b"HTTP/1.1 200 Connection Established\r\n\r\n").await?;
        let tls = self.0.tls.accept(stream).await?;
        let github = self.clone();
        let mut reader = BufReader::new(tls);
        while let Some(request) = http::read_request(&mut reader).await? {
            github.state().requests.push(format!("{host} {}", request.target));
            match github.answer(&host, &request) {
                Answer::Full(response) => http::write_response(reader.get_mut(), &response, false).await?,
                Answer::Truncated(head_len, bytes) => {
                    let stream = reader.get_mut();
                    write_start(stream, head_len, &bytes).await?;
                    let _ = stream.shutdown().await;
                    return Ok(());
                }
                Answer::Silent(start) => {
                    if let Some((head_len, bytes)) = start {
                        write_start(reader.get_mut(), head_len, &bytes).await?;
                    }
                    // Until the installer gives up and closes.
                    let _ = reader.read_u8().await;
                    return Ok(());
                }
            }
        }
        Ok(())
    }

    fn answer(&self, host: &str, request: &Request) -> Answer {
        if request.method != "GET" {
            return Answer::Full(Response::text(405, "GET only"));
        }
        match host {
            "raw.githubusercontent.com" if request.path() == SOURCE_PATH => {
                if self.state().source_silence {
                    return Answer::Silent(None);
                }
                let status = self.state().source_status.unwrap_or(200);
                Answer::Full(Response::new(status, "text/plain; charset=utf-8", self.source()))
            }
            "api.github.com" if request.path() == API_PATH => Answer::Full(self.list_page(request)),
            "github.com" => {
                // A file of a release the API lists.
                let listed = request.path().strip_prefix(DOWNLOAD_PATH);
                if let Some(file) = listed.filter(|file| self.state().files.contains_key(*file)) {
                    return Answer::Full(Response::redirect(&format!(
                        "https://release-assets.githubusercontent.com{ASSETS_PATH}{file}?sp=r&sig=fake"
                    )));
                }
                let Some(rest) = request.path().strip_prefix(RELEASES_PATH) else {
                    return Answer::Full(Response::text(404, "Not Found"));
                };
                let version = rest.split('/').next().unwrap_or("");
                if self.state().releases.iter().all(|r| r.version != version) {
                    return Answer::Full(Response::text(404, "Not Found"));
                }
                Answer::Full(Response::redirect(&format!(
                    "https://release-assets.githubusercontent.com/github-production-release-asset/1/{version}?sp=r&sig=fake"
                )))
            }
            "release-assets.githubusercontent.com" => {
                if let Some(file) = request.path().strip_prefix(ASSETS_PATH) {
                    return Answer::Full(match self.state().files.get(file) {
                        Some(file) => Response::new(200, "application/octet-stream", file.clone()),
                        None => Response::text(404, "Not Found"),
                    });
                }
                let version = request
                    .path()
                    .strip_prefix("/github-production-release-asset/1/")
                    .unwrap_or("")
                    .to_string();
                let state = self.state();
                let Some(release) = state.releases.iter().find(|r| r.version == version) else {
                    return Answer::Full(Response::text(404, "Not Found"));
                };
                if let Some(status) = state.asset_status {
                    return Answer::Full(Response::text(status, "fake failure"));
                }
                let bytes = state.asset_replace.clone().unwrap_or_else(|| release.ipa.clone());
                if let Some(n) = state.asset_truncate {
                    return Answer::Truncated(bytes.len(), bytes[..n.min(bytes.len())].to_vec());
                }
                if let Some(n) = state.asset_silence {
                    return Answer::Silent(Some((bytes.len(), bytes[..n.min(bytes.len())].to_vec())));
                }
                Answer::Full(Response::new(200, "application/octet-stream", bytes))
            }
            _ => Answer::Full(Response::text(404, "Not Found")),
        }
    }

    /// The page of the releases the API is asked for, `per_page` of them.
    fn list_page(&self, request: &Request) -> Response {
        // As GitHub's: a request must say what it comes from.
        if request.header("user-agent").is_none_or(str::is_empty) {
            return Response::text(403, "Request forbidden by administrative rules. Please make sure your request has a User-Agent header.");
        }
        let state = self.state();
        if let Some(status) = state.api_status {
            return Response::text(status, "fake failure");
        }
        let number = |key: &str, default: usize| request.query(key).and_then(|v| v.parse().ok()).unwrap_or(default);
        let (page, per_page) = (number("page", 1).max(1), number("per_page", 30).min(100));
        let listed: Vec<serde_json::Value> =
            state.listed.iter().skip((page - 1) * per_page).take(per_page).cloned().collect();
        Response::json(&listed.into())
    }
}

enum Answer {
    Full(Response),
    /// Announces the first number of bytes, sends the second, and closes.
    Truncated(usize, Vec<u8>),
    /// The same, or nothing at all, then neither a byte nor a close.
    Silent(Option<(usize, Vec<u8>)>),
}

/// An answer that announces LENGTH bytes, and these of them.
async fn write_start<S: AsyncWrite + Unpin>(stream: &mut S, length: usize, bytes: &[u8]) -> std::io::Result<()> {
    let head = format!("HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\nContent-Length: {length}\r\n\r\n");
    stream.write_all(head.as_bytes()).await?;
    stream.write_all(bytes).await?;
    stream.flush().await
}
