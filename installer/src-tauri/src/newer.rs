//! Whether an Installer newer than this one is out, for the window to say
//! so with the address of its file (docs/decisions/252.md): the Installer
//! does not update itself, and a player who keeps an old one meets, without
//! knowing it, what the newer ones mended.
//!
//! GitHub's API lists the project's releases, the newest first, an answer
//! at a time, as Cartouche for Mac reads them for its own updates
//! (builder/mac/Sources/BuilderKit/Updater.swift): the Installer's come
//! between Cartouche's and Cartouche for Mac's. Only a file of the project's
//! releases (repository.rs) that the project's key signed (update_signature.rs)
//! is named: the Installer never sends its player to any other.

use std::time::Duration;

use reqwest::{
    RequestBuilder,
    header::{ACCEPT, USER_AGENT},
};
use serde::{Deserialize, Serialize};
use tauri::{AppHandle, Runtime, State};

use crate::{
    cartouche::is_newer,
    environment::Environment,
    error::AppError,
    repository,
    update_signature::{self, Outcome},
};

/// What the tag of an Installer's release starts with, before its version,
/// and what the name of its file for this computer ends with, after it
/// (.github/workflows/installer.yml). None is published for Linux, where
/// only the tests run.
const TAG: &str = "installer-v";
const FILE: &str = if cfg!(windows) { "Windows.exe" } else { "Mac.dmg" };

/// The releases one answer lists, and the answers read at most until one
/// lists an Installer's: up to 25 of the others came between two of them.
const PER_PAGE: usize = 30;
const PAGES: usize = 10;

/// An Installer newer than this one.
#[derive(Debug, Clone, Serialize)]
pub struct NewerInstaller {
    pub version: String,
    /// Its file for this computer, which the player's browser downloads.
    pub url: String,
}

/// A release as GitHub's API lists it.
#[derive(Deserialize)]
struct Release {
    tag_name: String,
    draft: bool,
    prerelease: bool,
    assets: Vec<Asset>,
}

#[derive(Deserialize)]
struct Asset {
    name: String,
    browser_download_url: String,
    /// "sha256:", then the file's, which GitHub counts as it receives it.
    digest: Option<String>,
}

/// An Installer's file for this computer, with what tells whose it is.
struct File {
    version: String,
    name: String,
    url: String,
    sha256: String,
    signature_url: Option<String>,
}

impl Release {
    /// The Installer for this computer, in a release of the Installer that
    /// is out.
    fn installer(&self) -> Option<File> {
        let version = self.tag_name.strip_prefix(TAG).filter(|version| is_version(version))?;
        if self.draft || self.prerelease {
            return None;
        }
        let name = format!("Cartouche-Installer-{version}-{FILE}");
        let (url, asset) = self.file(&name)?;
        let sha256 = asset.digest.as_deref().and_then(|digest| digest.strip_prefix("sha256:")).unwrap_or_default();
        Some(File {
            version: version.to_string(),
            url,
            sha256: sha256.to_string(),
            signature_url: self.file(&format!("{name}.sig")).map(|(url, _)| url),
            name,
        })
    }

    /// The file published as NAME, and its address among the project's
    /// releases.
    fn file(&self, name: &str) -> Option<(String, &Asset)> {
        let asset = self.assets.iter().find(|asset| asset.name == name)?;
        Some((repository::repositories().release_download(&asset.browser_download_url)?, asset))
    }
}

/// Digits between dots: what a release of the Installer is named after, and
/// what the window shows.
fn is_version(text: &str) -> bool {
    text.split('.').all(|part| !part.is_empty() && part.bytes().all(|b| b.is_ascii_digit()))
}

/// What GitHub answers to REQUEST.
async fn answer(request: RequestBuilder) -> Result<String, AppError> {
    // Its API refuses a request that does not say what it comes from.
    let response = request
        .header(USER_AGENT, "Cartouche-Installer")
        .timeout(Duration::from_secs(30))
        .send()
        .await
        .map_err(|e| AppError::Download(e.to_string()))?;
    if !response.status().is_success() {
        return Err(AppError::Download(format!("GitHub answered HTTP {} to {}", response.status(), response.url())));
    }
    response.text().await.map_err(|e| AppError::Download(e.to_string()))
}

/// The newest Installer GitHub has for this computer.
async fn newest(env: &Environment) -> Result<Option<File>, AppError> {
    let project = repository::repositories().project;
    for page in 1..=PAGES {
        let url = format!("https://api.github.com/repos/{project}/releases?per_page={PER_PAGE}&page={page}");
        let listed = answer(env.http.get(url).header(ACCEPT, "application/vnd.github+json")).await?;
        let releases: Vec<Release> = serde_json::from_str(&listed)
            .map_err(|e| AppError::Download(format!("The project's releases do not read: {e}")))?;
        let newest = releases
            .iter()
            .filter_map(Release::installer)
            .reduce(|newest, file| if is_newer(&file.version, &newest.version) { file } else { newest });
        if newest.is_some() || releases.len() < PER_PAGE {
            return Ok(newest);
        }
    }
    Ok(None)
}

/// The newest Installer for this computer, when it is newer than VERSION.
async fn newer_than(version: &str, env: &Environment) -> Result<Option<NewerInstaller>, AppError> {
    let Some(file) = newest(env).await?.filter(|file| is_newer(&file.version, version)) else {
        return Ok(None);
    };
    let signature = match &file.signature_url {
        Some(url) => Some(answer(env.http.get(url)).await?),
        None => None,
    };
    let signing = &env.update_signing;
    if let Outcome::Refused(refusal) =
        update_signature::check(&file.name, &file.sha256, signature.as_deref().map(str::trim), &signing.keys, signing.rule)
    {
        return Err(AppError::Download(format!(
            "{} does not carry the signature of Cartouche's project ({}): the window does not name it",
            file.name,
            refusal.name()
        )));
    }
    Ok(Some(NewerInstaller { version: file.version, url: file.url }))
}

/// The newest Installer, when it is newer than this one, for the window to
/// say so.
#[tauri::command]
pub async fn newer_installer<R: Runtime>(
    app: AppHandle<R>,
    env: State<'_, Environment>,
) -> Result<Option<NewerInstaller>, AppError> {
    newer_than(&app.package_info().version.to_string(), &env).await
}
