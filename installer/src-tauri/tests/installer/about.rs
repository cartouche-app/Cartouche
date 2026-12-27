//! What the window puts first in all it copies for a report: which
//! installer, on which system.

use std::process::Command;

use serde_json::json;

use crate::harness::*;

/// This computer's version, as its own command tells it.
fn said_by_the_system() -> String {
    let (program, args): (&str, &[&str]) = if cfg!(target_os = "macos") {
        ("sw_vers", &["-productVersion"])
    } else if cfg!(windows) {
        ("cmd", &["/c", "ver"])
    } else {
        ("sh", &["-c", r#". /etc/os-release && printf %s "$PRETTY_NAME""#])
    };
    let said = Command::new(program).args(args).output().unwrap_or_else(|e| panic!("{program}: {e}"));
    let said = String::from_utf8_lossy(&said.stdout).trim().to_string();
    if !cfg!(windows) {
        return said;
    }
    // "Microsoft Windows [Version 10.0.26100.4061]", in the system's language.
    let version = said.split([' ', ']']).find_map(|word| word.strip_prefix("10.0."));
    version.unwrap_or_else(|| panic!("no version in {said:?}")).to_string()
}

#[test]
fn names_the_installer_and_the_system_it_runs_on() {
    let h = Harness::new();
    let about = h.invoke("about", json!({})).expect("about");
    let about = about.as_str().expect("a line");
    let version = &h.app.package_info().version;
    assert!(about.starts_with(&format!("Cartouche Installer {version}, ")), "{about}");
    let system = said_by_the_system();
    assert!(!system.is_empty() && about.contains(&system), "{about:?} does not name {system:?}");
    assert!(about.ends_with(&format!(", {}", std::env::consts::ARCH)), "{about}");
    assert_eq!(about.lines().count(), 1, "{about:?}");
}
