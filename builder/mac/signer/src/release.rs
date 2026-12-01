//! Cartouche's IPA, for an install over the copy on the iPhone: the newest
//! release its source lists, the one Cartouche's built-in SideStore updates
//! from, read on main of the project's repository and downloaded from its
//! releases on GitHub alone (repository.rs, app/repository.env,
//! docs/decisions/203.md), its signature by the project's key checked first
//! (update_signature.rs, docs/update-signing.md), and checked against the
//! source's size and SHA-256, as the Cartouche Installer does
//! (installer/src-tauri/src/cartouche.rs).

use std::path::Path;

use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use tokio::io::AsyncWriteExt;

use crate::repository;
use crate::update_signature::{self, Outcome, Settings};
use crate::{BUNDLE_ID, Environment, Failure, Kind, Result, Stage};

/// A release of Cartouche, as its source lists it.
#[derive(Clone, Debug, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Release {
    pub version: String,
    #[serde(rename(deserialize = "downloadURL"))]
    pub download_url: String,
    pub size: u64,
    pub sha256: String,
    /// The IPA's signature by the project's key (update_signature.rs).
    #[serde(default, skip_serializing)]
    pub signature: Option<String>,
}

#[derive(Deserialize)]
struct Source {
    apps: Vec<SourceApp>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct SourceApp {
    bundle_identifier: String,
    versions: Vec<Release>,
}

fn download_failure(message: impl Into<String>) -> Failure {
    Failure::new(Kind::Download, Stage::Download, message)
}

/// "0.16.2" as numbers, for the newest: a part's digits alone.
pub fn version_key(version: &str) -> Vec<u64> {
    version
        .split('.')
        .map(|part| part.chars().take_while(|c| c.is_ascii_digit()).collect::<String>().parse().unwrap_or(0))
        .collect()
}

/// The highest version SOURCE lists for Cartouche, from GitHub's releases,
/// its signature checked with the key and the rule this build was made with.
pub fn latest_in(source: &str) -> Result<Release> {
    latest_signed_in(source, &update_signature::settings())
}

fn latest_signed_in(source: &str, settings: &Settings) -> Result<Release> {
    let source: Source =
        serde_json::from_str(source).map_err(|e| download_failure(format!("Cartouche's source does not read: {e}")))?;
    let release = source
        .apps
        .into_iter()
        .filter(|app| app.bundle_identifier == BUNDLE_ID)
        .flat_map(|app| app.versions)
        .max_by_key(|release| version_key(&release.version))
        .ok_or_else(|| download_failure("Cartouche's source lists no release"))?;
    // Only GitHub serves Cartouche's IPA, from the project's releases, under
    // the address the source gives or the one the repository moved from:
    // downloaded from the project's own.
    let Some(download_url) = repository::repositories().release_download(&release.download_url) else {
        return Err(download_failure(format!(
            "Cartouche's source gives an IPA outside its GitHub releases: {}",
            release.download_url
        )));
    };
    let release = Release { download_url, ..release };
    if let Outcome::Refused(refusal) = update_signature::check_ipa(
        &release.version,
        &release.download_url,
        &release.sha256,
        release.signature.as_deref(),
        settings,
    ) {
        return Err(download_failure(format!(
            "Cartouche {} does not carry the signature of Cartouche's project ({}): it was not downloaded",
            release.version,
            refusal.name()
        )));
    }
    Ok(release)
}

/// GitHub out of reach, or a download cut short: the download's, which the
/// app says as such, never as Apple not answering (`network`).
fn network(e: reqwest::Error) -> Failure {
    download_failure(e.to_string())
}

/// The newest Cartouche its source lists.
pub async fn latest(env: &Environment) -> Result<Release> {
    let response = env.http.get(repository::repositories().source_url()).send().await.map_err(network)?;
    if !response.status().is_success() {
        return Err(download_failure(format!("Cartouche's source answered HTTP {}", response.status())));
    }
    let text = response.text().await.map_err(network)?;
    latest_in(&text)
}

/// Downloads RELEASE's IPA to DEST, checked against its size and SHA-256;
/// PROGRESS gets the fraction received. Nothing is left at DEST when it
/// fails.
pub async fn download<F: FnMut(f64)>(env: &Environment, release: &Release, dest: &Path, progress: F) -> Result<()> {
    let outcome = fetch(env, release, dest, progress).await;
    if outcome.is_err() {
        let _ = tokio::fs::remove_file(dest).await;
    }
    outcome
}

async fn fetch<F: FnMut(f64)>(env: &Environment, release: &Release, dest: &Path, mut progress: F) -> Result<()> {
    let mut response = env.http.get(&release.download_url).send().await.map_err(network)?;
    if !response.status().is_success() {
        return Err(download_failure(format!(
            "The download of Cartouche {} answered HTTP {}",
            release.version,
            response.status()
        )));
    }
    let written = |e: std::io::Error| crate::internal(format!("{}: {e}", dest.display()));
    let mut file = tokio::fs::File::create(dest).await.map_err(written)?;
    let mut hasher = Sha256::new();
    let mut received: u64 = 0;
    while let Some(chunk) = response.chunk().await.map_err(network)? {
        received += chunk.len() as u64;
        if received > release.size {
            return Err(download_failure(format!(
                "Cartouche {} is larger than its source says ({} bytes)",
                release.version, release.size
            )));
        }
        hasher.update(&chunk);
        file.write_all(&chunk).await.map_err(written)?;
        progress(received as f64 / release.size.max(1) as f64);
    }
    file.flush().await.map_err(written)?;
    if received != release.size {
        return Err(download_failure(format!(
            "Cartouche {} came short: {received} bytes of {}",
            release.version, release.size
        )));
    }
    let digest = hex::encode(hasher.finalize());
    if !digest.eq_ignore_ascii_case(&release.sha256) {
        return Err(download_failure(format!(
            "Cartouche {} is not the file its source lists: SHA-256 {digest}, expected {}",
            release.version, release.sha256
        )));
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::update_signature::Rule;

    /// What the source gives a release's IPAs under: the address the
    /// repository moved from, which copies given out before take alone
    /// (docs/decisions/203.md).
    const FORMER: &str = "https://github.com/clabeuhtegrite/Cartouche/releases/download/";
    /// Where the signer downloads them from.
    const PROJECT: &str = "https://github.com/cartouche-app/Cartouche/releases/download/";

    /// The newest release of SOURCE, whose entries carry no signature, as a
    /// build that accepts them reads it.
    fn unsigned(source: &str) -> Result<Release> {
        latest_signed_in(source, &Settings { key: None, rule: Rule::Accept })
    }

    fn source(versions: &[(&str, &str)]) -> String {
        let versions: Vec<serde_json::Value> = versions
            .iter()
            .map(|(version, url)| {
                serde_json::json!({ "version": version, "downloadURL": url, "size": 10, "sha256": "00" })
            })
            .collect();
        serde_json::json!({ "apps": [
            { "bundleIdentifier": "io.github.clabeuhtegrite.cartouche.other", "versions": [
                { "version": "9.0.0", "downloadURL": format!("{FORMER}v9.0.0/Other.ipa"), "size": 1, "sha256": "00" }
            ] },
            { "bundleIdentifier": BUNDLE_ID, "versions": versions },
        ] })
        .to_string()
    }

    #[test]
    fn the_newest_of_cartouches_releases() {
        let url = |v: &str| format!("{FORMER}v{v}/Cartouche-{v}.ipa");
        let listed = source(&[("0.9.0", &url("0.9.0")), ("0.16.2", &url("0.16.2")), ("0.16.10", &url("0.16.10"))]);
        let release = unsigned(&listed).expect("a release");
        assert_eq!(release.version, "0.16.10");
        assert_eq!(release.download_url, format!("{PROJECT}v0.16.10/Cartouche-0.16.10.ipa"));
    }

    #[test]
    fn from_the_projects_releases_under_either_address() {
        for given in [FORMER, PROJECT] {
            let listed = source(&[("0.19.0", &format!("{given}v0.19.0/Cartouche-0.19.0.ipa"))]);
            let release = unsigned(&listed).expect("a release");
            assert_eq!(release.download_url, format!("{PROJECT}v0.19.0/Cartouche-0.19.0.ipa"), "{given}");
        }
        assert_eq!(
            repository::repositories().source_url(),
            "https://raw.githubusercontent.com/cartouche-app/Cartouche/main/app/sidestore-source.json"
        );
    }

    #[test]
    fn never_an_ipa_from_elsewhere() {
        let listed = source(&[("0.16.2", "https://example.com/Cartouche-0.16.2.ipa")]);
        let failure = unsigned(&listed).expect_err("an IPA outside GitHub's releases");
        assert_eq!(failure.kind, Kind::Download);
        assert_eq!(unsigned(&source(&[])).expect_err("no release").kind, Kind::Download);
        assert_eq!(unsigned("not json").expect_err("no source").kind, Kind::Download);
    }

    #[test]
    fn the_ipas_signature_is_checked_before_it_downloads() {
        let vectors: serde_json::Value =
            serde_json::from_str(include_str!("../../../../app/update-signing-vectors.json")).unwrap();
        let case = vectors["cases"]
            .as_array()
            .unwrap()
            .iter()
            .find(|c| c["name"] == "Cartouche-0.19.0.ipa" && c["valid"] == true)
            .unwrap();
        let settings = |rule| Settings { key: vectors["key"].as_str().map(String::from), rule };
        let source = |version: &str, signature: Option<&str>| {
            serde_json::json!({ "apps": [{
            "bundleIdentifier": BUNDLE_ID,
            "versions": [{ "version": version, "downloadURL": format!("{FORMER}v0.19.0/Cartouche-0.19.0.ipa"),
                           "size": 10, "sha256": case["sha256"], "signature": signature }],
        }] })
            .to_string()
        };
        let signature = case["signature"].as_str();
        let release = latest_signed_in(&source("0.19.0", signature), &settings(Rule::Require)).unwrap();
        assert_eq!(release.signature.as_deref(), signature);
        // 0.19.0's IPA and signature under another version's number.
        let failure =
            latest_signed_in(&source("0.20.0", signature), &settings(Rule::Accept)).expect_err("another version");
        assert_eq!(failure.kind, Kind::Download);
        // No signature: taken until every copy checks them, then refused.
        assert!(latest_signed_in(&source("0.19.0", None), &settings(Rule::Accept)).is_ok());
        assert!(latest_signed_in(&source("0.19.0", None), &settings(Rule::Require)).is_err());
    }

    #[test]
    fn versions_by_their_numbers() {
        assert!(version_key("0.16.10") > version_key("0.16.2"));
        assert!(version_key("1.0") > version_key("0.99.99"));
        assert_eq!(version_key("0.16.2-beta"), vec![0, 16, 2]);
    }
}
