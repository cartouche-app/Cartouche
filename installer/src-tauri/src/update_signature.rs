//! The signatures of the project's releases (docs/update-signing.md,
//! decision 191). Each file a release of Cartouche publishes is signed with
//! the project's Ed25519 key, by a job of the Release workflow that only main
//! reaches. A signature signs the file's published name, which holds its
//! version, and its SHA-256:
//!
//! ```text
//! Cartouche signed file 1\n<name>\n<sha256, 64 lowercase hex digits>\n
//! ```
//!
//! The source gives it beside the IPA's SHA-256 ("signature"). The
//! Installer checks it before it downloads Cartouche, and so does
//! cartouche-signer, Cartouche for Mac's, which takes this file by its path
//! (builder/mac/signer/src/release.rs): with the public half of the key and
//! the rule for a release without a signature that app/update-signing.env
//! gives the build. app/update-signing-vectors.json gives the signatures
//! every checker of the project agrees on; the tests below read it.

use base64::{Engine, engine::general_purpose::STANDARD};
use ed25519_dalek::{Signature, VerifyingKey};

pub const HEADER: &str = "Cartouche signed file 1";

/// app/update-signing.env, as the build found it.
const SETTINGS: &str = include_str!("../../../app/update-signing.env");

/// What a copy does with a release that carries no signature.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Rule {
    /// Takes it, as before signatures: a signature that is there must still
    /// be the project's key's.
    Accept,
    /// Refuses it.
    Require,
}

/// Why a release was refused.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Refusal {
    /// No signature, and the rule requires one.
    Missing,
    /// A signature that is not the project's key's for this file.
    Wrong,
    /// A signature, a name or a SHA-256 not in the shape a release gives.
    Malformed,
    /// This build has no key to check it with.
    NoKey,
}

impl Refusal {
    /// Its name, as Cartouche and Cartouche for Mac give it.
    pub fn name(self) -> &'static str {
        match self {
            Refusal::Missing => "missing",
            Refusal::Wrong => "wrong",
            Refusal::Malformed => "malformed",
            Refusal::NoKey => "noKey",
        }
    }
}

/// What came of a check.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Outcome {
    /// The project's key signed this very file.
    Signed,
    /// No signature, which the rule accepts.
    Unsigned,
    Refused(Refusal),
}

/// The public half of the key, in base64, and the rule.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Settings {
    pub key: Option<String>,
    pub rule: Rule,
}

/// The settings TEXT gives, in app/update-signing.env's shape: a rule other
/// than accept requires a signature.
pub fn settings_in(text: &str) -> Settings {
    let mut key = None;
    let mut rule = Rule::Require;
    for line in text.lines().map(str::trim).filter(|line| !line.is_empty() && !line.starts_with('#')) {
        let (name, value) = line.split_once('=').unwrap_or((line, ""));
        match name.trim() {
            "CARTOUCHE_UPDATE_KEY" if !value.trim().is_empty() => key = Some(value.trim().to_string()),
            "CARTOUCHE_UPDATE_SIGNATURES" => rule = if value.trim() == "accept" { Rule::Accept } else { Rule::Require },
            _ => {}
        }
    }
    Settings { key, rule }
}

/// The settings this build was made with.
pub fn settings() -> Settings {
    settings_in(SETTINGS)
}

fn is_name(name: &str) -> bool {
    let mut chars = name.chars();
    name.len() <= 200
        && chars.next().is_some_and(|c| c.is_ascii_alphanumeric())
        && chars.all(|c| c.is_ascii_alphanumeric() || matches!(c, '.' | '-' | '_'))
}

fn is_sha256(text: &str) -> bool {
    text.len() == 64 && text.bytes().all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
}

/// What the signature of the file published as NAME, of SHA256, signs; None
/// when NAME is not a published file's name or SHA256 not 64 lowercase
/// hexadecimal digits.
pub fn message(name: &str, sha256: &str) -> Option<Vec<u8>> {
    (is_name(name) && is_sha256(sha256)).then(|| format!("{HEADER}\n{name}\n{sha256}\n").into_bytes())
}

/// Whether the file published as NAME, of SHA256, may be taken with
/// SIGNATURE, in base64, under RULE, KEY being the public half of the
/// project's key in base64.
pub fn check(name: &str, sha256: &str, signature: Option<&str>, key: Option<&str>, rule: Rule) -> Outcome {
    let Some(signature) = signature.filter(|s| !s.is_empty()) else {
        return if rule == Rule::Require { Outcome::Refused(Refusal::Missing) } else { Outcome::Unsigned };
    };
    let Some(key) = key
        .and_then(|key| STANDARD.decode(key).ok())
        .and_then(|bytes| <[u8; 32]>::try_from(bytes.as_slice()).ok())
        .and_then(|bytes| VerifyingKey::from_bytes(&bytes).ok())
    else {
        return Outcome::Refused(Refusal::NoKey);
    };
    let (Some(message), Some(signed)) = (
        message(name, sha256),
        STANDARD.decode(signature).ok().and_then(|bytes| <[u8; 64]>::try_from(bytes.as_slice()).ok()),
    ) else {
        return Outcome::Refused(Refusal::Malformed);
    };
    match key.verify_strict(&message, &Signature::from_bytes(&signed)) {
        Ok(()) => Outcome::Signed,
        Err(_) => Outcome::Refused(Refusal::Wrong),
    }
}

/// Whether Cartouche's IPA of VERSION, which the source gives at
/// DOWNLOAD_URL with SHA256 and SIGNATURE, may be taken: the signature of
/// Cartouche-VERSION.ipa, the name it is published under, and an address
/// that ends with that name.
pub fn check_ipa(
    version: &str,
    download_url: &str,
    sha256: &str,
    signature: Option<&str>,
    settings: &Settings,
) -> Outcome {
    let name = format!("Cartouche-{version}.ipa");
    let outcome = check(&name, sha256, signature, settings.key.as_deref(), settings.rule);
    if outcome == Outcome::Signed && !download_url.ends_with(&format!("/{name}")) {
        return Outcome::Refused(Refusal::Wrong);
    }
    outcome
}

#[cfg(test)]
mod tests {
    use super::*;

    const VECTORS: &str = include_str!("../../../app/update-signing-vectors.json");

    fn vectors() -> serde_json::Value {
        serde_json::from_str(VECTORS).expect("the vectors read")
    }

    #[test]
    fn the_message_is_the_one_every_checker_builds() {
        let vectors = vectors();
        let given = &vectors["message"];
        assert_eq!(
            message(given["name"].as_str().unwrap(), given["sha256"].as_str().unwrap()).unwrap(),
            given["text"].as_str().unwrap().as_bytes()
        );
    }

    #[test]
    fn every_signature_checks_as_the_vectors_say() {
        let vectors = vectors();
        let key = vectors["key"].as_str();
        for case in vectors["cases"].as_array().unwrap() {
            let outcome = check(
                case["name"].as_str().unwrap(),
                case["sha256"].as_str().unwrap(),
                case["signature"].as_str(),
                key,
                Rule::Require,
            );
            assert_eq!(outcome == Outcome::Signed, case["valid"].as_bool().unwrap(), "{}", case["why"]);
        }
    }

    #[test]
    fn only_a_published_name_and_a_lowercase_sha256() {
        let sha = "a".repeat(64);
        for name in [
            "",
            "../Cartouche.ipa",
            "Cartouche/0.19.0.ipa",
            "Cartouche 0.19.0.ipa",
            "Cartouche.ipa\n",
            ".hidden",
            "Cartouche-é.ipa",
        ] {
            assert!(message(name, &sha).is_none(), "{name:?}");
        }
        for sha256 in [String::new(), "A".repeat(64), "a".repeat(63), "g".repeat(64)] {
            assert!(message("Cartouche-0.19.0.ipa", &sha256).is_none(), "{sha256:?}");
        }
    }

    #[test]
    fn a_rule_says_what_to_do_without_a_signature() {
        let vectors = vectors();
        let key = vectors["key"].as_str();
        let case = vectors["cases"].as_array().unwrap().iter().find(|c| c["valid"].as_bool().unwrap()).unwrap();
        let (name, sha) = (case["name"].as_str().unwrap(), case["sha256"].as_str().unwrap());
        for rule in [Rule::Accept, Rule::Require] {
            assert_eq!(check(name, sha, case["signature"].as_str(), key, rule), Outcome::Signed);
            assert_eq!(check(name, sha, case["signature"].as_str(), None, rule), Outcome::Refused(Refusal::NoKey));
            assert_eq!(
                check(name, &sha.to_uppercase(), case["signature"].as_str(), key, rule),
                Outcome::Refused(Refusal::Malformed)
            );
        }
        assert_eq!(check(name, sha, None, key, Rule::Accept), Outcome::Unsigned);
        assert_eq!(check(name, sha, Some(""), key, Rule::Accept), Outcome::Unsigned);
        assert_eq!(check(name, sha, None, key, Rule::Require), Outcome::Refused(Refusal::Missing));
    }

    #[test]
    fn the_ipa_is_the_one_its_signature_names() {
        let vectors = vectors();
        let case = vectors["cases"]
            .as_array()
            .unwrap()
            .iter()
            .find(|c| c["name"] == "Cartouche-0.19.0.ipa" && c["valid"].as_bool().unwrap())
            .unwrap();
        let settings = Settings { key: vectors["key"].as_str().map(String::from), rule: Rule::Require };
        let (sha, signature) = (case["sha256"].as_str().unwrap(), case["signature"].as_str());
        let url = "https://github.com/clabeuhtegrite/Cartouche/releases/download/v0.19.0/Cartouche-0.19.0.ipa";
        assert_eq!(check_ipa("0.19.0", url, sha, signature, &settings), Outcome::Signed);
        // Not another version's IPA under this version's number, nor
        // another file at this version's signature.
        assert_eq!(check_ipa("0.20.0", url, sha, signature, &settings), Outcome::Refused(Refusal::Wrong));
        let elsewhere = "https://github.com/clabeuhtegrite/Cartouche/releases/download/v0.18.0/Cartouche-0.18.0.ipa";
        assert_eq!(check_ipa("0.19.0", elsewhere, sha, signature, &settings), Outcome::Refused(Refusal::Wrong));
    }

    #[test]
    fn the_settings_come_from_update_signing_env() {
        let key = format!("{}=", "A".repeat(43));
        assert_eq!(
            settings_in(&format!("# a comment\nCARTOUCHE_UPDATE_KEY={key}\nCARTOUCHE_UPDATE_SIGNATURES=accept\n")),
            Settings { key: Some(key.clone()), rule: Rule::Accept }
        );
        assert_eq!(settings_in("CARTOUCHE_UPDATE_SIGNATURES=require").rule, Rule::Require);
        // Anything else requires one.
        assert_eq!(settings_in("CARTOUCHE_UPDATE_SIGNATURES=Accept").rule, Rule::Require);
        assert_eq!(settings_in(""), Settings { key: None, rule: Rule::Require });
        assert_eq!(settings_in("CARTOUCHE_UPDATE_KEY=\n").key, None);
    }

    #[test]
    fn the_build_has_the_repositorys_key_and_rule() {
        let settings = settings();
        let key = settings.key.expect("app/update-signing.env gives the public key");
        assert_eq!(STANDARD.decode(key).expect("the key is base64").len(), 32);
        assert!(
            SETTINGS.contains("CARTOUCHE_UPDATE_SIGNATURES=accept")
                || SETTINGS.contains("CARTOUCHE_UPDATE_SIGNATURES=require")
        );
    }
}
