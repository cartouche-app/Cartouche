//! Which installer this is, on which system: what the window puts first in
//! all it copies for a report. An error says neither, and whoever read one
//! had to ask the player for both.

use tauri::{AppHandle, Runtime};

/// "Cartouche Installer 0.2.10, macOS 26.2 (25C56), aarch64", for the window
/// to copy (src/clipboard.ts).
#[tauri::command]
pub fn about<R: Runtime>(app: AppHandle<R>) -> String {
    format!("Cartouche Installer {}, {}, {}", app.package_info().version, system(), std::env::consts::ARCH)
}

/// This computer's system, with its version, or its name alone when it does
/// not say.
fn system() -> String {
    #[cfg(target_os = "macos")]
    let system = std::fs::read("/System/Library/CoreServices/SystemVersion.plist").ok().and_then(|file| macos(&file));
    #[cfg(windows)]
    let system = {
        let version = windows_version::OsVersion::current();
        Some(windows(version.build, windows_version::revision(), windows_version::is_server()))
    };
    #[cfg(target_os = "linux")]
    let system = std::fs::read_to_string("/etc/os-release").ok().and_then(|file| linux(&file));
    system.unwrap_or_else(|| std::env::consts::OS.to_string())
}

/// "macOS 26.2 (25C56)", from the FILE where a Mac keeps it.
#[cfg(any(target_os = "macos", test))]
fn macos(file: &[u8]) -> Option<String> {
    let version: plist::Dictionary = plist::from_bytes(file).ok()?;
    let part = |key: &str| version.get(key).and_then(plist::Value::as_string);
    Some(format!("macOS {} ({})", part("ProductVersion")?, part("ProductBuildVersion")?))
}

/// "Windows 11 (26100.4061)": Windows 11 still calls itself 10.0, and is told
/// by its BUILD.
#[cfg(any(windows, test))]
fn windows(build: u32, revision: u32, server: bool) -> String {
    let name = match build {
        _ if server => "Windows Server",
        22000.. => "Windows 11",
        _ => "Windows 10",
    };
    format!("{name} ({build}.{revision})")
}

/// "Ubuntu 24.04.3 LTS", from /etc/os-release.
#[cfg(any(target_os = "linux", test))]
fn linux(file: &str) -> Option<String> {
    let name = file.lines().find_map(|line| line.strip_prefix("PRETTY_NAME="))?.trim_matches(['"', '\'']);
    (!name.is_empty()).then(|| name.to_string())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_what_each_system_says_of_itself() {
        let file = br#"<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>ProductBuildVersion</key><string>25C56</string>
<key>ProductName</key><string>macOS</string>
<key>ProductVersion</key><string>26.2</string>
</dict></plist>"#;
        assert_eq!(macos(file).as_deref(), Some("macOS 26.2 (25C56)"));
        assert_eq!(macos(b"not a plist"), None);

        assert_eq!(windows(26100, 4061, false), "Windows 11 (26100.4061)");
        assert_eq!(windows(22000, 1, false), "Windows 11 (22000.1)");
        assert_eq!(windows(19045, 5854, false), "Windows 10 (19045.5854)");
        assert_eq!(windows(26100, 4061, true), "Windows Server (26100.4061)");

        assert_eq!(linux("NAME=\"Ubuntu\"\nPRETTY_NAME=\"Ubuntu 24.04.3 LTS\"\n").as_deref(), Some("Ubuntu 24.04.3 LTS"));
        assert_eq!(linux("PRETTY_NAME=Alpine\n").as_deref(), Some("Alpine"));
        assert_eq!(linux("NAME=x\nPRETTY_NAME=\"\"\n"), None);
    }
}
