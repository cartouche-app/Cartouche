//! What iloader does not do: download Cartouche itself, check it, and put the
//! pairing file in Cartouche once it is installed.

use std::{
    io::Read,
    path::{Path, PathBuf},
};

use idevice::{IdeviceService, installation_proxy::InstallationProxyClient};
use isideload::sideload::application::SpecialApp;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use tauri::{AppHandle, Manager, Runtime, State, Window};
use tokio::io::AsyncWriteExt;
use tracing::{info, warn};

use crate::{
    device::{DeviceInfo, DeviceInfoMutex, get_provider},
    environment::Environment,
    error::AppError,
    operation::Operation,
    pairing::place_file,
    repository,
    sideload::{SideloaderMutex, sideload},
    imported_signing::{ImportedSigning, HANDOFF_FILE},
    update_signature::{self, Outcome, Settings},
};

/// Cartouche's bundle identifier, CARTOUCHE_BUNDLE_ID in app/config.env.
/// isideload installs it as this identifier followed by the team's.
pub const BUNDLE_ID: &str = "io.github.clabeuhtegrite.cartouche";

/// Where Cartouche's built-in SideStore reads its pairing file, in Cartouche's
/// Documents: the place iloader uses for a LiveContainer+SideStore.
const PAIRING_PATH: &str = "SideStore/Documents/ALTPairingFile.mobiledevicepairing";

#[derive(Debug, Clone, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Release {
    pub version: String,
    #[serde(default)]
    pub date: String,
    #[serde(rename(deserialize = "downloadURL"))]
    pub download_url: String,
    pub size: u64,
    pub sha256: String,
    #[serde(default, rename(deserialize = "localizedDescription"))]
    pub notes: String,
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

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct InstalledCartouche {
    pub bundle_id: String,
    pub version: Option<String>,
}

fn version_key(version: &str) -> Vec<u64> {
    version
        .split('.')
        .map(|part| {
            part.chars()
                .take_while(|c| c.is_ascii_digit())
                .collect::<String>()
                .parse()
                .unwrap_or(0)
        })
        .collect()
}

/// Whether VERSION is newer than OTHER: 0.2.10 is newer than 0.2.9.
pub(crate) fn is_newer(version: &str, other: &str) -> bool {
    version_key(version) > version_key(other)
}

/// The highest version the source lists, its signature checked with the key
/// and the rule of SETTINGS: in the app, those this build was made with
/// (Environment::system, update_signature.rs).
/// app/tests/test_installer_source.py reads the source as this does, for a
/// pull request that changes only the source, which does not build the
/// installer.
fn latest_signed_in(source: &str, settings: &Settings) -> Result<Release, AppError> {
    let source: Source = serde_json::from_str(source)
        .map_err(|e| AppError::Download(format!("Cartouche's source does not read: {e}")))?;
    let release = source
        .apps
        .into_iter()
        .filter(|app| app.bundle_identifier == BUNDLE_ID)
        .flat_map(|app| app.versions)
        .max_by_key(|release| version_key(&release.version))
        .ok_or_else(|| AppError::Download("Cartouche's source lists no release".into()))?;
    // Only GitHub serves Cartouche's IPA, from the project's releases, under
    // the address the source gives or the one the repository moved from:
    // downloaded from the project's own (repository.rs).
    let Some(download_url) = repository::repositories().release_download(&release.download_url) else {
        return Err(AppError::Download(format!(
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
        return Err(AppError::Download(format!(
            "Cartouche {} does not carry the signature of Cartouche's project ({}): it was not downloaded",
            release.version,
            refusal.name()
        )));
    }
    Ok(release)
}

/// What stopped a request to GitHub. Of a server that went quiet, reqwest
/// says only that the request or its body had an error.
fn github_failed(error: reqwest::Error) -> AppError {
    AppError::Download(if error.is_timeout() { "GitHub did not answer in time".into() } else { error.to_string() })
}

/// The newest Cartouche its source lists, read on main of the project's
/// repository (repository.rs): the source Cartouche's built-in SideStore
/// reads for its updates, every release of Cartouche with its IPA's
/// address, size, SHA-256 and signature.
pub async fn latest_release(env: &Environment) -> Result<Release, AppError> {
    let response = env
        .http
        .get(repository::repositories().source_url())
        .send()
        .await
        .map_err(github_failed)?;
    if !response.status().is_success() {
        return Err(AppError::Download(format!(
            "Cartouche's source answered HTTP {}",
            response.status()
        )));
    }
    let text = response
        .text()
        .await
        .map_err(github_failed)?;
    latest_signed_in(&text, &env.update_signing)
}

/// The newest Cartouche, for the window to name before it installs it.
#[tauri::command]
pub async fn cartouche_release(env: State<'_, Environment>) -> Result<Release, AppError> {
    latest_release(&env).await
}

/// Downloads the release's IPA to `dest`, and checks its size and SHA-256
/// against the source's.
async fn download(
    env: &Environment,
    release: &Release,
    dest: &Path,
    progress: impl Fn(f32) -> std::future::Ready<()>,
) -> Result<(), AppError> {
    let mut response = env
        .http
        .get(&release.download_url)
        .send()
        .await
        .map_err(github_failed)?;
    if !response.status().is_success() {
        return Err(AppError::Download(format!(
            "The download of Cartouche {} answered HTTP {}",
            release.version,
            response.status()
        )));
    }
    let mut file = tokio::fs::File::create(dest).await.map_err(|e| {
        AppError::Filesystem("Failed to create the downloaded file".into(), e.to_string())
    })?;
    let mut hasher = Sha256::new();
    let mut received: u64 = 0;
    while let Some(chunk) = response
        .chunk()
        .await
        .map_err(github_failed)?
    {
        received += chunk.len() as u64;
        if received > release.size {
            return Err(AppError::Download(format!(
                "Cartouche {} is larger than its source says ({} bytes)",
                release.version, release.size
            )));
        }
        hasher.update(&chunk);
        file.write_all(&chunk).await.map_err(|e| {
            AppError::Filesystem("Failed to write the downloaded file".into(), e.to_string())
        })?;
        progress(received as f32 / release.size.max(1) as f32).await;
    }
    file.flush().await.map_err(|e| {
        AppError::Filesystem("Failed to write the downloaded file".into(), e.to_string())
    })?;
    if received != release.size {
        return Err(AppError::Download(format!(
            "Cartouche {} came short: {received} bytes of {}",
            release.version, release.size
        )));
    }
    let digest = hex::encode(hasher.finalize());
    if !digest.eq_ignore_ascii_case(&release.sha256) {
        return Err(AppError::Download(format!(
            "Cartouche {} is not the file its source lists: SHA-256 {digest}, expected {}",
            release.version, release.sha256
        )));
    }
    Ok(())
}

/// The app in an IPA, as its Payload/<name>.app/Info.plist says.
#[derive(Debug, PartialEq, Eq)]
pub struct IpaApp {
    pub bundle_id: String,
    /// Cartouche for the player's own certificate, which a signing app signs
    /// on the iPhone (Cartouche-<version>-Own-Certificate.ipa,
    /// app/scripts/own_certificate_ipa.py): CartoucheImportedSigning set.
    pub own_certificate: bool,
}

/// The IPA at `path`, open, once `check_entries` took it.
fn open_ipa(path: &Path) -> Result<zip::ZipArchive<std::fs::File>, AppError> {
    let file = std::fs::File::open(path)
        .map_err(|e| AppError::Filesystem("Failed to open the IPA".into(), e.to_string()))?;
    let mut archive = zip::ZipArchive::new(file)
        .map_err(|e| AppError::NotCartouche(format!("The file is not an IPA: {e}")))?;
    check_entries(&mut archive)?;
    Ok(archive)
}

/// Refuses an IPA that holds anything but files and folders, stored or
/// deflated, as Cartouche's IPA does (app/scripts/package.sh zips it without
/// links), before anything unpacks it (decision 193). isideload and imported
/// signing unpack it with the zip read here. zip 8, which isideload took up
/// to 0.5, made a symbolic link without looking where it leads: through one,
/// its extraction wrote outside its folder (GHSA-hjqx-j4rw-g7xv) or took
/// memory without bound (GHSA-q7v9-x93c-xqv3), and the signing after it
/// wrote the certificate over a file of the player's. zip 9, which isideload
/// 0.6 takes, mends both, and an IPA with a link is still none of
/// Cartouche's. The crate's other decoders, off in this build, stay out of
/// reach whatever another crate turns on.
pub(crate) fn check_entries<R: std::io::Read + std::io::Seek>(
    archive: &mut zip::ZipArchive<R>,
) -> Result<(), AppError> {
    for index in 0..archive.len() {
        let entry = archive
            .by_index_raw(index)
            .map_err(|e| AppError::NotCartouche(format!("The IPA does not read: {e}")))?;
        let refused = if entry.is_symlink() {
            "This IPA holds a symbolic link, which Cartouche's never does"
        } else if !matches!(
            entry.compression(),
            zip::CompressionMethod::Stored | zip::CompressionMethod::Deflated
        ) {
            "This IPA uses a compression Cartouche's never uses"
        } else {
            continue;
        };
        warn!("Refused the IPA for its entry {:?}", entry.name().unwrap_or_default());
        return Err(AppError::NotCartouche(refused.into()));
    }
    Ok(())
}

/// `check_entries` on the IPA at `path`, right before something unpacks it.
pub(crate) fn check_ipa(path: &Path) -> Result<(), AppError> {
    open_ipa(path).map(drop)
}

/// The app in the IPA at `path`, from its Payload/<name>.app/Info.plist.
pub fn ipa_app(path: &Path) -> Result<IpaApp, AppError> {
    let mut archive = open_ipa(path)?;
    let name = archive
        .file_names()
        .find_map(|name| match name {
            Ok(name) => {
                let parts: Vec<&str> = name.split('/').collect();
                (parts.len() == 3
                    && parts[0] == "Payload"
                    && parts[1].ends_with(".app")
                    && parts[2] == "Info.plist")
                    .then(|| Ok(name.into_owned()))
            }
            Err(e) => Some(Err(e)),
        })
        .transpose()
        .map_err(|e| AppError::NotCartouche(format!("The IPA does not read: {e}")))?
        .ok_or_else(|| AppError::NotCartouche("The IPA holds no app".into()))?;
    let mut data = Vec::new();
    archive
        .by_name(&name)
        .map_err(|e| AppError::NotCartouche(e.to_string()))?
        .read_to_end(&mut data)
        .map_err(|e| AppError::NotCartouche(e.to_string()))?;
    let info = plist::Value::from_reader(std::io::Cursor::new(data))
        .map_err(|e| AppError::NotCartouche(format!("The app's Info.plist does not read: {e}")))?;
    let info = info.as_dictionary();
    let bundle_id = info
        .and_then(|d| d.get("CFBundleIdentifier"))
        .and_then(|v| v.as_string())
        .map(str::to_string)
        .ok_or_else(|| AppError::NotCartouche("The app has no bundle identifier".into()))?;
    let own_certificate = info
        .and_then(|d| d.get("CartoucheImportedSigning"))
        .and_then(plist::Value::as_boolean)
        == Some(true);
    Ok(IpaApp { bundle_id, own_certificate })
}

/// Whether an installed app's identifier is Cartouche's: Cartouche's own, or
/// Cartouche's followed by a team identifier, as isideload installs it.
fn is_cartouche(bundle_id: &str) -> bool {
    bundle_id == BUNDLE_ID
        || bundle_id
            .strip_prefix(BUNDLE_ID)
            .and_then(|rest| rest.strip_prefix('.'))
            .is_some_and(|team| !team.is_empty() && team.chars().all(|c| c.is_ascii_alphanumeric()))
}

/// Whether an installed app is Cartouche: by its identifier (`is_cartouche`),
/// or, under the identifier of the one app a player's profile is made for,
/// by the identifier its Info.plist keeps for Cartouche's source
/// (CartoucheBundleIdentifier, app/scripts/package.sh), which the iPhone
/// lists with the rest of it.
fn is_cartouche_app(bundle_id: &str, app: &plist::Value) -> bool {
    is_cartouche(bundle_id)
        || app
            .as_dictionary()
            .and_then(|d| d.get("CartoucheBundleIdentifier"))
            .and_then(plist::Value::as_string)
            == Some(BUNDLE_ID)
}

/// The name an installed app shows on the Home Screen.
fn app_name(bundle_id: &str, app: &plist::Value) -> String {
    let info = app.as_dictionary();
    ["CFBundleDisplayName", "CFBundleName"]
        .iter()
        .find_map(|key| {
            info.and_then(|d| d.get(*key))
                .and_then(plist::Value::as_string)
                .filter(|name| !name.trim().is_empty())
        })
        .unwrap_or(bundle_id)
        .to_string()
}

/// The apps the player installed on the iPhone, by identifier, each with
/// what the iPhone lists of it.
async fn user_apps(
    env: &Environment,
    device: &DeviceInfo,
) -> Result<std::collections::HashMap<String, plist::Value>, AppError> {
    let provider = get_provider(env, device).await?;
    let mut installation_proxy = InstallationProxyClient::connect(&provider)
        .await
        .map_err(|e| {
            AppError::DeviceComsWithMessage(
                "Failed to connect to installation proxy".into(),
                e.to_string(),
            )
        })?;
    installation_proxy
        .get_apps(Some("User"), None)
        .await
        .map_err(|e| {
            AppError::DeviceComsWithMessage("Failed to get installed apps".into(), e.to_string())
        })
}

/// Cartouche as the iPhone lists it, if it is installed.
pub async fn find_installed(
    env: &Environment,
    device: &DeviceInfo,
) -> Result<Option<InstalledCartouche>, AppError> {
    find_installed_where(env, device, is_cartouche_app).await
}

/// The newest Cartouche on the iPhone of the apps `is_it` takes for it.
async fn find_installed_where(
    env: &Environment,
    device: &DeviceInfo,
    is_it: fn(&str, &plist::Value) -> bool,
) -> Result<Option<InstalledCartouche>, AppError> {
    let apps = user_apps(env, device).await?;
    // More than one when two Apple IDs installed it: the iPhone runs either.
    let mut found: Vec<InstalledCartouche> = apps
        .into_iter()
        .filter(|(bundle_id, app)| is_it(bundle_id, app))
        .map(|(bundle_id, app)| InstalledCartouche {
            version: app
                .as_dictionary()
                .and_then(|d| d.get("CFBundleShortVersionString"))
                .and_then(|v| v.as_string())
                .map(str::to_string),
            bundle_id,
        })
        .collect();
    found.sort_by_key(|app| std::cmp::Reverse(version_key(app.version.as_deref().unwrap_or(""))));
    Ok(found.into_iter().next())
}

fn selected_device(device_state: &State<'_, DeviceInfoMutex>) -> Result<crate::device::DeviceInfoWithPairing, AppError> {
    let guard = device_state.lock().unwrap();
    guard.clone().ok_or(AppError::NoDeviceSelected)
}

/// The Cartouche installed on the selected iPhone, if any.
#[tauri::command]
pub async fn installed_cartouche(
    env: State<'_, Environment>,
    device_state: State<'_, DeviceInfoMutex>,
) -> Result<Option<InstalledCartouche>, AppError> {
    let device = selected_device(&device_state)?;
    find_installed(&env, &device.info).await
}

/// Puts the selected iPhone's pairing file where Cartouche's built-in
/// SideStore reads it. Cartouche sees it there on its next start.
async fn place_pairing(
    env: &Environment,
    device_state: &State<'_, DeviceInfoMutex>,
) -> Result<(), AppError> {
    let device = selected_device(device_state)?;
    // An Apple ID installs Cartouche under its own identifier: never the
    // copy a player's profile signed under another app's (no pairing file
    // renews it).
    let installed = find_installed_where(env, &device.info, |bundle_id, _| is_cartouche(bundle_id))
        .await?
        .ok_or_else(|| {
            AppError::CartoucheMissing("The iPhone does not list Cartouche among its apps".into())
        })?;
    info!("Placing the pairing file in {}", installed.bundle_id);
    let provider = get_provider(env, &device.info).await?;
    place_file(device.pairing, &provider, installed.bundle_id, PAIRING_PATH.into()).await
}

/// Downloads the newest Cartouche, or takes the IPA of Cartouche at
/// `ipa_path`, signs and installs it with the imported identity or Apple ID.
/// Account signing requests Increased Memory Limit and transfers pairing;
/// imported signing uses only the supplied profile's permissions and hands
/// the identity to Cartouche for game signing.
#[tauri::command]
pub async fn install_cartouche_operation<R: Runtime>(
    handle: AppHandle<R>,
    window: Window<R>,
    env: State<'_, Environment>,
    device_state: State<'_, DeviceInfoMutex>,
    sideloader_state: State<'_, SideloaderMutex>,
    ipa_path: Option<String>,
    imported_signing: Option<ImportedSigning>,
) -> Result<(), AppError> {
    let op = Operation::new("install_cartouche".to_string(), &window);
    op.start("download")?;
    if device_state.lock().unwrap().is_none() {
        return op.fail("download", AppError::NoDeviceSelected);
    }
    if imported_signing.is_none() && sideloader_state.lock().unwrap().is_none() {
        return op.fail("download", AppError::NotLoggedIn);
    }
    let (path, downloaded): (PathBuf, bool) = match ipa_path {
        Some(path) => {
            let path = PathBuf::from(path);
            let IpaApp { bundle_id, own_certificate } = op.fail_if_err("download", ipa_app(&path))?;
            if bundle_id != BUNDLE_ID {
                return op.fail(
                    "download",
                    AppError::NotCartouche(format!(
                        "This IPA holds {bundle_id}, not Cartouche: games go into Cartouche, from its Import"
                    )),
                );
            }
            // Cartouche for the player's own certificate, signed with an
            // Apple ID, would start in that mode: asking for a certificate,
            // without the Apple ID's setup, and with no extension to keep a
            // game behind the console. The option for the player's own
            // certificate takes it as any Cartouche IPA.
            if own_certificate && imported_signing.is_none() {
                return op.fail(
                    "download",
                    // Short enough for the line the window gives a step's
                    // error, its name first: the file's own.
                    AppError::NotCartouche("Own-Certificate IPA: with an Apple ID, pick Cartouche-<version>.ipa".into()),
                );
            }
            (path, false)
        }
        None => {
            let release = op.fail_if_err("download", latest_release(&env).await)?;
            let dir = op.fail_if_err(
                "download",
                handle
                    .path()
                    .temp_dir()
                    .map_err(|e| AppError::Filesystem("Failed to get temp dir".into(), e.to_string())),
            )?;
            let dest = dir.join(format!("Cartouche-{}.ipa", release.version));
            info!("Downloading Cartouche {} from {}", release.version, release.download_url);
            if let Err(e) = download(&env, &release, &dest, op.progress_reporter("download")).await {
                let _ = tokio::fs::remove_file(&dest).await;
                return op.fail("download", e);
            }
            (dest, true)
        }
    };
    op.move_on("download", "install")?;
    if let Some(signing) = imported_signing {
        let device = op.fail_if_err("install", selected_device(&device_state))?;
        let signing_path = path.clone();
        let udid = device.info.udid.clone();
        let signed = tokio::task::spawn_blocking(move || signing.sign(&signing_path, &udid)).await;
        if downloaded { let _ = tokio::fs::remove_file(&path).await; }
        let signed = op.fail_if_err("install", signed.map_err(|_| AppError::Misc("Local signing stopped unexpectedly.".into())).and_then(|result| result))?;
        if signed.bundle_id != BUNDLE_ID {
            // Under the one app the profile is made for, Cartouche would
            // take the place of that app if the iPhone has it: iOS keeps
            // one app per identifier, and its data goes with it.
            let apps = op.fail_if_err("install", user_apps(&env, &device.info).await)?;
            if let Some(app) = apps.get(&signed.bundle_id).filter(|app| !is_cartouche_app(&signed.bundle_id, app)) {
                let name = app_name(&signed.bundle_id, app);
                return op.fail("install", AppError::ProfileAppInstalled(signed.bundle_id.clone(), name));
            }
            info!("Installing Cartouche as {}, the App ID of the profile", signed.bundle_id);
        }
        let provider = op.fail_if_err("install", get_provider(&env, &device.info).await)?;
        let progress = op.progress_reporter("install");
        // Keep the private temporary workspace alive until upload completes.
        let installed = isideload::sideload::install::install_app(&provider, &signed.app_path, |percent| { drop(progress(percent as f32 / 100.0)); }).await;
        op.fail_if_err("install", installed.map_err(AppError::from))?;
        progress(1.0).await;
        op.move_on("install", "pairing")?;
        op.fail_if_err("pairing", place_file(signed.handoff, &provider, signed.bundle_id.clone(), HANDOFF_FILE.into()).await)?;
        drop(signed.workspace);
        op.complete("pairing")?;
        return Ok(());
    }
    let installed = sideload(
        &env,
        &device_state,
        &sideloader_state,
        path.to_string_lossy().to_string(),
        Some(op.progress_reporter("install")),
    )
    .await;
    if downloaded {
        let _ = tokio::fs::remove_file(&path).await;
    }
    let special = op.fail_if_err("install", installed)?;
    if special != Some(SpecialApp::SideStoreLc) {
        // isideload gives SideStore's certificate only to an app it takes for
        // a LiveContainer+SideStore: Cartouche, by its SideStore framework.
        warn!("isideload did not take the IPA for a LiveContainer+SideStore: {special:?}");
    }
    op.move_on("install", "pairing")?;
    op.fail_if_err("pairing", place_pairing(&env, &device_state).await)?;
    op.complete("pairing")?;
    Ok(())
}

/// Puts the pairing file in the Cartouche already installed, for an iPhone
/// whose pairing changed: after Delete Stored Pairing, or an iPhone erased.
#[tauri::command]
pub async fn place_cartouche_pairing_operation<R: Runtime>(
    window: Window<R>,
    env: State<'_, Environment>,
    device_state: State<'_, DeviceInfoMutex>,
) -> Result<(), AppError> {
    let op = Operation::new("place_cartouche_pairing".to_string(), &window);
    op.start("pairing")?;
    op.fail_if_err("pairing", place_pairing(&env, &device_state).await)?;
    op.complete("pairing")?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::update_signature::Rule;

    /// The newest release of SOURCE, whose entries carry no signature, as a
    /// build that accepts them reads it.
    fn unsigned(source: &str) -> Result<Release, AppError> {
        latest_signed_in(source, &Settings { keys: Vec::new(), rule: Rule::Accept })
    }

    const SOURCE: &str = r#"{
      "name": "Cartouche",
      "apps": [{
        "name": "Cartouche",
        "bundleIdentifier": "io.github.clabeuhtegrite.cartouche",
        "versions": [
          {"version": "0.2.0", "date": "2026-11-06T14:58:29Z",
           "downloadURL": "https://github.com/clabeuhtegrite/Cartouche/releases/download/v0.2.0/Cartouche-0.2.0.ipa",
           "size": 36526590, "sha256": "19d4", "localizedDescription": "Home"},
          {"version": "0.10.0", "date": "2026-12-01T00:00:00Z",
           "downloadURL": "https://github.com/clabeuhtegrite/Cartouche/releases/download/v0.10.0/Cartouche-0.10.0.ipa",
           "size": 1, "sha256": "ab"},
          {"version": "0.1.3", "date": "2026-11-06T10:41:49Z",
           "downloadURL": "https://github.com/clabeuhtegrite/Cartouche/releases/download/v0.1.3/Cartouche-0.1.3.ipa",
           "size": 2, "sha256": "cd"}
        ]
      }]
    }"#;

    #[test]
    fn takes_the_highest_version() {
        let release = unsigned(SOURCE).unwrap();
        assert_eq!(release.version, "0.10.0");
        assert_eq!(release.size, 1);
        assert!(release.notes.is_empty());
    }

    #[test]
    fn reads_cartouches_own_source() {
        // The source the release workflow writes, as the installer reads it
        // from main: a change of its shape shows up here first.
        let source = include_str!("../../../app/sidestore-source.json");
        let release = latest_signed_in(source, &update_signature::settings()).unwrap();
        assert!(release.download_url.ends_with(&format!("/v{0}/Cartouche-{0}.ipa", release.version)));
        assert_eq!(release.sha256.len(), 64);
        assert!(release.sha256.chars().all(|c| c.is_ascii_hexdigit()));
        assert!(release.size > 1_000_000);
    }

    #[test]
    fn reads_an_entry_with_the_ipa_for_the_players_own_certificate() {
        // Since the version of November 15, the release workflow lists the
        // IPA a signing app on the iPhone signs beside the IPA
        // (app/scripts/add_release.py): only Cartouche reads those three
        // fields, and the installer still installs the IPA itself.
        let source = SOURCE.replace(
            r#""size": 1, "sha256": "ab"}"#,
            r#""size": 1, "sha256": "ab",
           "ownCertificateDownloadURL": "https://github.com/clabeuhtegrite/Cartouche/releases/download/v0.10.0/Cartouche-0.10.0-Own-Certificate.ipa",
           "ownCertificateSize": 2, "ownCertificateSHA256": "cd"}"#,
        );
        assert_ne!(source, SOURCE);
        let release = unsigned(&source).unwrap();
        assert_eq!(release.version, "0.10.0");
        assert!(release.download_url.ends_with("/v0.10.0/Cartouche-0.10.0.ipa"));
        assert_eq!((release.size, release.sha256.as_str()), (1, "ab"));
    }

    #[test]
    fn the_ipas_signature_is_checked_before_it_downloads() {
        let vectors: serde_json::Value =
            serde_json::from_str(include_str!("../../../app/update-signing-vectors.json")).unwrap();
        let case = vectors["cases"].as_array().unwrap().iter()
            .find(|c| c["name"] == "Cartouche-0.19.0.ipa" && c["valid"] == true).unwrap();
        let settings = |rule| Settings { keys: vec![vectors["key"].as_str().unwrap().to_string()], rule };
        let source = |version: &str, signature: Option<&str>| serde_json::json!({ "apps": [{
            "bundleIdentifier": BUNDLE_ID,
            "versions": [{ "version": version, "downloadURL": "https://github.com/clabeuhtegrite/Cartouche/releases/download/v0.19.0/Cartouche-0.19.0.ipa",
                           "size": 10, "sha256": case["sha256"], "signature": signature }],
        }] }).to_string();
        let signature = case["signature"].as_str();
        let release = latest_signed_in(&source("0.19.0", signature), &settings(Rule::Require)).unwrap();
        assert_eq!(release.signature.as_deref(), signature);
        // 0.19.0's IPA and signature under another version's number.
        assert!(matches!(latest_signed_in(&source("0.20.0", signature), &settings(Rule::Accept)), Err(AppError::Download(_))));
        // No signature: taken until every copy checks them, then refused.
        assert!(latest_signed_in(&source("0.19.0", None), &settings(Rule::Accept)).is_ok());
        assert!(matches!(latest_signed_in(&source("0.19.0", None), &settings(Rule::Require)), Err(AppError::Download(_))));
    }

    #[test]
    fn takes_the_ipa_under_either_repository_from_the_projects() {
        // The source gives the IPA under the address the repository moved
        // from, which the Installers given out before take alone, until
        // they are gone; then under the project's (docs/decisions/203.md).
        let project = "https://github.com/cartouche-app/Cartouche/releases/download/v0.10.0/Cartouche-0.10.0.ipa";
        assert_eq!(unsigned(SOURCE).unwrap().download_url, project);
        let source = SOURCE.replace(
            "https://github.com/clabeuhtegrite/Cartouche/releases/download/v0.10.0/",
            "https://github.com/cartouche-app/Cartouche/releases/download/v0.10.0/",
        );
        assert_ne!(source, SOURCE);
        assert_eq!(unsigned(&source).unwrap().download_url, project);
    }

    #[test]
    fn refuses_an_ipa_outside_the_releases() {
        let source = SOURCE.replace(
            "https://github.com/clabeuhtegrite/Cartouche/releases/download/v0.10.0/",
            "https://example.com/",
        );
        assert!(matches!(unsigned(&source), Err(AppError::Download(_))));
    }

    #[test]
    fn refuses_a_source_without_cartouche() {
        let source = SOURCE.replace("io.github.clabeuhtegrite.cartouche", "com.example.other");
        assert!(unsigned(&source).is_err());
    }

    #[test]
    fn knows_cartouche_by_its_identifier() {
        assert!(is_cartouche("io.github.clabeuhtegrite.cartouche"));
        assert!(is_cartouche("io.github.clabeuhtegrite.cartouche.ABCDE12345"));
        assert!(!is_cartouche("io.github.clabeuhtegrite.cartouche.installer.X"));
        assert!(!is_cartouche("io.github.clabeuhtegrite.cartouchex"));
        assert!(!is_cartouche("io.github.clabeuhtegrite.cartouche."));
        assert!(!is_cartouche("com.kdt.livecontainer"));
    }

    #[test]
    fn knows_cartouche_under_the_identifier_of_a_players_profile() {
        let listed = |keys: &[(&str, &str)]| {
            let mut info = plist::Dictionary::new();
            for (key, value) in keys {
                info.insert((*key).into(), (*value).into());
            }
            plist::Value::Dictionary(info)
        };
        let cartouche = listed(&[("CFBundleName", "Cartouche"), ("CartoucheBundleIdentifier", BUNDLE_ID)]);
        assert!(is_cartouche_app("app.walnut8211.radish6181", &cartouche));
        assert!(is_cartouche_app(BUNDLE_ID, &listed(&[])));
        let other = listed(&[("CFBundleDisplayName", "Signer"), ("CFBundleName", "SignerApp")]);
        assert!(!is_cartouche_app("app.walnut8211.radish6181", &other));
        assert!(!is_cartouche_app("app.walnut8211.radish6181", &listed(&[("CartoucheBundleIdentifier", "com.example")])));
        // The name it shows on the Home Screen, else its identifier.
        assert_eq!(app_name("app.walnut8211.radish6181", &other), "Signer");
        assert_eq!(app_name("com.example.game", &listed(&[("CFBundleName", "Game")])), "Game");
        assert_eq!(app_name("com.example.game", &listed(&[("CFBundleDisplayName", " ")])), "com.example.game");
    }

    #[test]
    fn reads_the_bundle_identifier_of_an_ipa() {
        let dir = std::env::temp_dir().join(format!("cartouche-installer-test-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join("Cartouche.ipa");
        let mut writer = zip::ZipWriter::new(std::fs::File::create(&path).unwrap());
        let options = zip::write::SimpleFileOptions::default();
        writer.add_directory("Payload/LiveContainer.app/", options).unwrap();
        writer
            .start_file("Payload/LiveContainer.app/Frameworks/SideStore.framework/Info.plist", options)
            .unwrap();
        std::io::Write::write_all(&mut writer, b"not this one").unwrap();
        writer.start_file("Payload/LiveContainer.app/Info.plist", options).unwrap();
        let mut info = plist::Dictionary::new();
        info.insert("CFBundleIdentifier".into(), BUNDLE_ID.into());
        plist::Value::Dictionary(info).to_writer_binary(&mut writer).unwrap();
        writer.finish().unwrap();
        assert_eq!(ipa_app(&path).unwrap(), IpaApp { bundle_id: BUNDLE_ID.into(), own_certificate: false });
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn knows_the_ipa_for_the_players_own_certificate() {
        let dir = std::env::temp_dir().join(format!("cartouche-installer-own-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let ipa = |name: &str, imported: Option<plist::Value>| {
            let path = dir.join(name);
            let mut writer = zip::ZipWriter::new(std::fs::File::create(&path).unwrap());
            writer
                .start_file("Payload/LiveContainer.app/Info.plist", zip::write::SimpleFileOptions::default())
                .unwrap();
            let mut info = plist::Dictionary::new();
            info.insert("CFBundleIdentifier".into(), BUNDLE_ID.into());
            if let Some(imported) = imported {
                info.insert("CartoucheImportedSigning".into(), imported);
            }
            plist::Value::Dictionary(info).to_writer_xml(&mut writer).unwrap();
            writer.finish().unwrap();
            path
        };
        let own = ipa("Cartouche-0.13.0-Own-Certificate.ipa", Some(plist::Value::from(true)));
        assert_eq!(ipa_app(&own).unwrap(), IpaApp { bundle_id: BUNDLE_ID.into(), own_certificate: true });
        // Only a true says it.
        for (name, imported) in [
            ("false.ipa", Some(plist::Value::from(false))),
            ("text.ipa", Some(plist::Value::from("YES"))),
            ("none.ipa", None),
        ] {
            assert!(!ipa_app(&ipa(name, imported)).unwrap().own_certificate, "{name}");
        }
        std::fs::remove_dir_all(&dir).unwrap();
    }

    /// Cartouche's Info.plist, deflated, and its PkgInfo, stored, then what
    /// `add` writes.
    fn ipa_with(add: impl FnOnce(&mut zip::ZipWriter<std::io::Cursor<Vec<u8>>>)) -> Vec<u8> {
        use std::io::Write;
        let options = zip::write::SimpleFileOptions::default();
        let mut writer = zip::ZipWriter::new(std::io::Cursor::new(Vec::new()));
        writer.add_directory("Payload/LiveContainer.app/", options).unwrap();
        writer.start_file("Payload/LiveContainer.app/Info.plist", options).unwrap();
        writer.write_all(b"<plist version=\"1.0\"><dict/></plist>").unwrap();
        writer
            .start_file(
                "Payload/LiveContainer.app/PkgInfo",
                options.compression_method(zip::CompressionMethod::Stored),
            )
            .unwrap();
        writer.write_all(b"APPL????").unwrap();
        add(&mut writer);
        writer.finish().unwrap().into_inner()
    }

    fn checked(bytes: Vec<u8>) -> Result<(), AppError> {
        check_entries(&mut zip::ZipArchive::new(std::io::Cursor::new(bytes)).unwrap())
    }

    #[test]
    fn takes_an_ipa_of_files_and_folders_stored_or_deflated() {
        checked(ipa_with(|_| {})).unwrap();
    }

    #[test]
    fn refuses_an_ipa_that_holds_a_symbolic_link() {
        // Even one that stays in the app: zip 8 read a link's text only as
        // a later entry went through it, and one to the root of the disk
        // with one whose text stays in the folder put a file outside it
        // (decision 193).
        let bytes = ipa_with(|writer| {
            writer
                .add_symlink("Payload/LiveContainer.app/Current", "Info.plist", zip::write::SimpleFileOptions::default())
                .unwrap();
        });
        let Err(AppError::NotCartouche(message)) = checked(bytes) else { panic!("took a link") };
        assert_eq!(message, "This IPA holds a symbolic link, which Cartouche's never does");
        // The window shows a step's error on one line of about 70 characters.
        assert!(message.chars().count() <= 70, "longer than the window's line: {message}");
    }

    #[test]
    fn refuses_an_ipa_compressed_otherwise() {
        use std::io::Write;
        // Shrink, Implode, Deflate64, bzip2, LZMA and Zstandard: off in this
        // build, whose zip unpacks only what is stored or deflated.
        for method in [1u16, 6, 9, 12, 14, 93] {
            let mut bytes = ipa_with(|writer| {
                let stored = zip::write::SimpleFileOptions::default().compression_method(zip::CompressionMethod::Stored);
                writer.start_file("Payload/LiveContainer.app/Assets.car", stored).unwrap();
                writer.write_all(b"packed otherwise").unwrap();
            });
            // The entry's method, in its local header and in the central
            // directory's.
            let name: &[u8] = b"Payload/LiveContainer.app/Assets.car";
            let mut patched = 0;
            for at in 0..bytes.len() - 46 {
                let (name_at, length_at, method_at) = match &bytes[at..at + 4] {
                    b"PK\x03\x04" => (at + 30, at + 26, at + 8),
                    b"PK\x01\x02" => (at + 46, at + 28, at + 10),
                    _ => continue,
                };
                let length = u16::from_le_bytes([bytes[length_at], bytes[length_at + 1]]) as usize;
                if bytes.get(name_at..name_at + length) == Some(name) {
                    bytes[method_at..method_at + 2].copy_from_slice(&method.to_le_bytes());
                    patched += 1;
                }
            }
            assert_eq!(patched, 2, "method {method}");
            let Err(AppError::NotCartouche(message)) = checked(bytes) else { panic!("took method {method}") };
            assert_eq!(message, "This IPA uses a compression Cartouche's never uses");
        }
    }
}
