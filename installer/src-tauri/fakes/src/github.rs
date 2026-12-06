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

use std::{
    net::SocketAddr,
    sync::{Arc, Mutex, MutexGuard},
};

use base64::{Engine, prelude::BASE64_STANDARD};
use ed25519_dalek::Signer;
use sha2::Digest;
use tokio::{
    io::{AsyncWriteExt, BufReader},
    net::{TcpListener, TcpStream},
};
use tokio_rustls::TlsAcceptor;

use crate::{
    http::{self, Request, Response},
    tls::TestCa,
};

pub const SOURCE_PATH: &str = "/cartouche-app/Cartouche/main/app/sidestore-source.json";
/// The project's releases' files, before v<version>/<name>.
const RELEASES_PATH: &str = "/cartouche-app/Cartouche/releases/download/v";
pub const BUNDLE_ID: &str = "io.github.clabeuhtegrite.cartouche";
const HOSTS: [&str; 3] = ["raw.githubusercontent.com", "github.com", "release-assets.githubusercontent.com"];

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
    /// Serves these bytes in place of the IPA (same size, other content).
    pub asset_replace: Option<Vec<u8>>,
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
                    stream
                        .write_all(
                            format!(
                                "HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\nContent-Length: {head_len}\r\n\r\n"
                            )
                            .as_bytes(),
                        )
                        .await?;
                    stream.write_all(&bytes).await?;
                    stream.flush().await?;
                    let _ = stream.shutdown().await;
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
                let status = self.state().source_status.unwrap_or(200);
                Answer::Full(Response::new(status, "text/plain; charset=utf-8", self.source()))
            }
            "github.com" => {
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
                Answer::Full(Response::new(200, "application/octet-stream", bytes))
            }
            _ => Answer::Full(Response::text(404, "Not Found")),
        }
    }
}

enum Answer {
    Full(Response),
    /// Announces the first number of bytes, sends the second, and closes.
    Truncated(usize, Vec<u8>),
}
