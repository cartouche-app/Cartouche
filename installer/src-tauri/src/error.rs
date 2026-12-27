use std::collections::{BTreeMap, HashSet};

use idevice::IdeviceError;
use isideload::SideloadError;
use rootcause::{Report, hooks::builtin_hooks::location::Location};
use serde::Serialize;
use serde::ser::{SerializeStruct, Serializer};

use crate::anisette::MACHINE_REFUSED;

#[derive(Debug, thiserror::Error, Clone, strum::AsRefStr, strum::VariantNames)]
#[strum(serialize_all = "snake_case")]
pub enum AppError {
    #[error("{0}")]
    MaxApps(String),
    #[error("{0}")]
    NotEnoughAppIds(String),
    /// Apple will not register one more device of its kind on the Apple
    /// Account's team (developer error 5405): the team has as many iPhones,
    /// or iPads, as Apple allows. The kind, when Apple's message names one
    /// the installer installs on, then the report.
    #[error("{1}")]
    MaxDevices(Option<&'static str>, String),
    #[error("{0}")]
    DeviceComs(String),
    #[error("{0}")]
    Underage(String),
    #[error("{0}")]
    AccountLocked(String),
    /// Apple refused the anisette machine the sign-in came from, before the
    /// password, and each of those the installer made after it (anisette.rs).
    #[error("{0}")]
    MachineRefused(String),
    /// The player typed no two-factor code in the time the sign-in waits for
    /// it (account.rs).
    #[error("{0}")]
    NoCode(String),
    #[error("{0}")]
    Developer(String),
    #[error("{0}")]
    Auth(String),
    #[error("{0}")]
    Download(String),
    #[error("{0}: {1}")]
    HouseArrest(String, String),
    #[error("{0}")]
    RemotePairing(String),
    #[error("{0}: {1}")]
    LockdownPairing(String, String),
    #[error("{0} canceled")]
    Canceled(String),
    #[error("Failed to emit status to frontend: {0}")]
    OperationUpdate(String),
    #[error("{0}: {1}")]
    DeviceComsWithMessage(String, String),
    #[error("{0}: {1}")]
    Usbmuxd(String, String),
    #[error("Not logged in")]
    NotLoggedIn,
    #[error("No device selected")]
    NoDeviceSelected,
    #[error("{0}")]
    Anisette(String),
    #[error("{0}")]
    Keyring(String),
    #[error("Keyring error: {0} - {1}")]
    KeyringWithMessage(String, String),
    #[error("{0}: {1}")]
    Storage(String, String),
    #[error("{0}")]
    Misc(String),
    #[error("{0}: {1}")]
    Filesystem(String, String),
    #[error("{0}")]
    NotCartouche(String),
    #[error("{0}")]
    CartoucheMissing(String),
    #[error("This provisioning profile is for {0}, not Cartouche")]
    ProfileForAnotherApp(String),
    /// The profile's one app, `{0}`, is on the iPhone already as `{1}`:
    /// Cartouche signed under its identifier would replace it.
    #[error("{1} already uses {0}, the App ID of this provisioning profile: Cartouche would replace it")]
    ProfileAppInstalled(String, String),
}

impl AppError {
    /// What the window's texts for this error fill in, as {{name}}: the
    /// kind of device Apple will not register one more of.
    fn values(&self) -> Option<BTreeMap<&'static str, &'static str>> {
        match self {
            AppError::MaxDevices(Some(device), _) => Some(BTreeMap::from([("device", *device)])),
            _ => None,
        }
    }
}

impl Serialize for AppError {
    fn serialize<S>(&self, serializer: S) -> Result<S::Ok, S::Error>
    where
        S: Serializer,
    {
        let values = self.values();
        let mut state = serializer.serialize_struct("AppError", 2 + usize::from(values.is_some()))?;
        state.serialize_field("type", self.as_ref())?;
        state.serialize_field("message", &self.to_string())?;
        if let Some(values) = values {
            state.serialize_field("values", &values)?;
        }
        state.end()
    }
}

/// The report as the window shows it and the player copies it: what went
/// wrong, step by step, without the file and line of the code each step
/// came from. Those name the folders of the computer that built the
/// installer (/Users/runner/.cargo/registry/…, issue #510), which tell the
/// player nothing; the steps' own words find them in the code.
fn report_text(report: &Report) -> String {
    let locations: HashSet<String> = report
        .iter_reports()
        .flat_map(|step| {
            step.attachments()
                .iter()
                .filter_map(|attachment| attachment.downcast_inner::<Location>().map(Location::to_string))
                .collect::<Vec<_>>()
        })
        .collect();
    report
        .to_string()
        .lines()
        .filter(|line| !locations.contains(line.trim_start_matches([' ', '│', '├', '╰', '─'])))
        .collect::<Vec<_>>()
        .join("\n")
}

/// The kind of device Apple's message for 5405 names, of those the
/// installer installs on: "Your development team has reached the maximum
/// number of registered iPad devices."
fn registered_kind(message: &str) -> Option<&'static str> {
    ["iPhone", "iPad"]
        .into_iter()
        .find(|kind| message.contains(&format!("registered {kind} devices")))
}

// from rootcause report
impl From<Report> for AppError {
    fn from(report: Report) -> Self {
        let report_str = report_text(&report);

        for cause in report.iter_reports() {
            // The installer's own, given to isideload as the answer to a
            // question it asked (account.rs).
            if let Some(error) = cause.downcast_current_context::<AppError>() {
                return error.clone();
            }
            if cause.downcast_current_context::<keyring::Error>().is_some() {
                return AppError::Keyring(report_str);
            }
            if let Some(err) = cause.downcast_current_context::<SideloadError>() {
                match err {
                    &SideloadError::AuthWithMessage(code, _) => match code {
                        -20209 => return AppError::AccountLocked(report_str),
                        MACHINE_REFUSED => return AppError::MachineRefused(report_str),
                        _ => {
                            return AppError::Auth(report_str);
                        }
                    },
                    SideloadError::DeveloperError(code, message) => match *code {
                        1102 => return AppError::Underage(report_str),
                        5405 => return AppError::MaxDevices(registered_kind(message), report_str),
                        _ => {
                            return AppError::Developer(report_str);
                        }
                    },
                    SideloadError::IdeviceError(idev_err) => match idev_err {
                        IdeviceError::Socket(_) => {
                            return AppError::DeviceComs(report_str);
                        }
                        IdeviceError::ApplicationVerificationFailed(e) => {
                            if e.contains("maximum number of installed apps") {
                                return AppError::MaxApps(report_str);
                            }
                        }
                        _ => {}
                    },
                    _ => {}
                }
            }
            let cause_str = cause.to_string();
            if cause_str.contains("Not enough available app IDs") {
                return AppError::NotEnoughAppIds(report_str);
            }
            if cause_str.contains("Failed to get anisette data for login")
                || cause_str.contains("Failed to get anisette client info")
                || cause_str.contains("Failed to get anisette headers")
            {
                return AppError::Anisette(report_str);
            }
        }

        AppError::Misc(report_str)
    }
}

#[cfg(test)]
mod tests {
    use strum::VariantNames;

    use super::*;

    /// The window picks what to suggest by the error's type: every type the
    /// installer gives has its entry in errors.tsx, and errors.tsx names no
    /// type the installer no longer gives.
    #[test]
    fn the_window_knows_every_error() {
        let errors = include_str!("../../src/errors.tsx");
        let start = errors.find("export const errorSuggestionKeys = {").expect("errorSuggestionKeys");
        let end = start + errors[start..].find("} as const;").expect("its end");
        let known: Vec<&str> = errors[start..end]
            .lines()
            .skip(1)
            .filter_map(|line| line.trim().split_once(':').map(|(key, _)| key))
            .filter(|key| !key.is_empty() && key.chars().all(|c| c.is_ascii_lowercase() || c == '_'))
            .collect();
        for variant in AppError::VARIANTS {
            assert!(known.contains(variant), "errors.tsx has no suggestions for {variant}");
        }
        for key in &known {
            assert!(AppError::VARIANTS.contains(key), "errors.tsx names {key}, which the installer never gives");
        }
    }

    /// A report as isideload gives one when Apple will not register the
    /// device: Apple's error, then the step that asked, each with the file
    /// and line of the code it came from.
    fn device_refused(message: &str) -> Report {
        rootcause::report!(SideloadError::DeveloperError(5405, message.into()))
            .context("Failed to add developer device")
            .into_dynamic()
    }

    #[test]
    fn says_which_device_apple_will_not_register_one_more_of() {
        for device in ["iPad", "iPhone"] {
            let message = format!("Your development team has reached the maximum number of registered {device} devices.");
            let error = serde_json::to_value(AppError::from(device_refused(&message))).unwrap();
            assert_eq!(error["type"], "max_devices", "{error}");
            assert_eq!(error["values"], serde_json::json!({ "device": device }), "{error}");
        }
        // A kind the installer does not install on, or none named: the
        // window says "device".
        let message = "Your development team has reached the maximum number of registered Apple TV devices.";
        let error = serde_json::to_value(AppError::from(device_refused(message))).unwrap();
        assert_eq!(error["type"], "max_devices", "{error}");
        assert_eq!(error.get("values"), None, "{error}");
    }

    /// Issue #510: the report named the folders of the computer that built
    /// the installer, a line under each step.
    #[test]
    fn a_report_says_each_step_without_the_files_of_the_code() {
        let message = "Your development team has reached the maximum number of registered iPad devices.";
        let shown = AppError::from(device_refused(message)).to_string();
        assert_eq!(shown.lines().filter(|line| line.contains("● Failed to add developer device")).count(), 1, "{shown}");
        assert!(shown.lines().last().is_some_and(|line| line.ends_with(&format!("● Developer error 5405: {message}"))), "{shown}");
        assert!(!shown.contains(file!()) && !shown.contains(".rs:"), "{shown}");
    }

    #[test]
    fn serializes_as_the_window_reads_it() {
        let error = AppError::DeviceComsWithMessage("Failed to get device".into(), "gone".into());
        assert_eq!(
            serde_json::to_value(&error).unwrap(),
            serde_json::json!({ "type": "device_coms_with_message", "message": "Failed to get device: gone" })
        );
    }
}
