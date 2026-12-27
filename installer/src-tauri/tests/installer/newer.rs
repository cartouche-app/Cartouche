//! A newer Installer (docs/decisions/252.md): which release of the
//! project's the window names, with its file for this computer, and what it
//! never names.

use cartouche_installer_lib::update_signature::Rule;
use serde_json::{Value, json};

use crate::harness::*;

/// This computer's file, in a release of the Installer: the Mac's on Linux,
/// where only the tests run.
const FILE: &str = if cfg!(windows) { "Windows.exe" } else { "Mac.dmg" };

/// The newer Installer the window shows, or null.
fn newer(h: &Harness) -> Value {
    h.invoke("newer_installer", json!({})).unwrap_or_else(|e| panic!("{e}\n{}", h.report()))
}

fn file(version: &str) -> String {
    format!("Cartouche-Installer-{version}-{FILE}")
}

/// What the window is told of VERSION, once it is out.
fn named(version: &str) -> Value {
    let url = format!(
        "https://github.com/cartouche-app/Cartouche/releases/download/installer-v{version}/{}",
        file(version)
    );
    json!({ "version": version, "url": url })
}

/// The newest release GitHub lists, changed by CHANGE.
fn change(h: &Harness, change: impl Fn(&mut Value)) {
    change(&mut h.github.state().listed[0]);
}

/// The file NAME of a RELEASE GitHub lists.
fn asset<'a>(release: &'a mut Value, name: &str) -> &'a mut Value {
    let assets = release["assets"].as_array_mut().expect("the release's files");
    assets.iter_mut().find(|asset| asset["name"] == name).unwrap_or_else(|| panic!("no {name}"))
}

/// The refusal of the newest release, which the window names nothing for.
fn refused(h: &Harness, refusal: &str) {
    let error = h.invoke("newer_installer", json!({})).expect_err("named all the same");
    assert_eq!(error_type(&error), "download", "{error}");
    let said = format!("does not carry the signature of Cartouche's project ({refusal})");
    assert!(error["message"].as_str().unwrap().contains(&said), "{error}");
}

#[test]
fn names_a_newer_installer_with_its_file_for_this_computer() {
    // The tests' installer is 0.2.9: 0.2.10 is newer.
    let h = Harness::new();
    h.github.publish_installer("0.2.10");
    assert_eq!(newer(&h), named("0.2.10"));
    // From GitHub alone, and its signature alone: the player's browser
    // downloads the file.
    let github = h.github.state();
    assert!(github.refused.is_empty(), "{:?}", github.refused);
    let signature = format!("installer-v0.2.10/{}.sig", file("0.2.10"));
    assert_eq!(
        github.requests,
        [
            "api.github.com /repos/cartouche-app/Cartouche/releases?per_page=30&page=1".to_string(),
            format!("github.com /cartouche-app/Cartouche/releases/download/{signature}"),
            format!("release-assets.githubusercontent.com /github-production-release-asset/2/{signature}?sp=r&sig=fake"),
        ]
    );
}

#[test]
fn says_nothing_while_this_one_is_the_newest() {
    let h = Harness::new();
    assert_eq!(newer(&h), Value::Null, "without a release");
    for version in ["0.1.12", INSTALLER_VERSION] {
        h.github.publish_installer(version);
        assert_eq!(newer(&h), Value::Null, "with {version} out");
    }
    // Cartouche's own versions are not the Installer's.
    h.github.list("v0.26.0", vec![("Cartouche-0.26.0.ipa".into(), b"Cartouche".to_vec())]);
    h.github.list("builder-v0.17.0", vec![("Cartouche-Builder-0.17.0.dmg".into(), b"Cartouche".to_vec())]);
    assert_eq!(newer(&h), Value::Null);
}

#[test]
fn finds_it_behind_the_projects_other_releases() {
    let h = Harness::new();
    let others = |count: usize| {
        for number in 0..count {
            h.github.list(&format!("v0.30.{number}"), vec![("Cartouche.ipa".into(), b"Cartouche".to_vec())]);
        }
    };
    let pages = || {
        let asked = std::mem::take(&mut h.github.state().requests);
        asked.iter().filter(|request| request.starts_with("api.github.com ")).count()
    };
    // Without one, every page is read, and no more.
    others(35);
    assert_eq!(newer(&h), Value::Null);
    assert_eq!(pages(), 2);
    h.github.publish_installer("0.2.10");
    others(35);
    assert_eq!(newer(&h), named("0.2.10"));
    assert_eq!(pages(), 2);
    // The newest of those out, whichever came last.
    h.github.publish_installer("0.3.0");
    h.github.publish_installer("0.2.11");
    assert_eq!(newer(&h), named("0.3.0"));
    assert_eq!(pages(), 1);
}

#[test]
fn passes_over_a_release_that_is_not_out_for_this_computer() {
    let h = Harness::new();
    type Change = fn(&mut Value);
    let changes: [(&str, Change); 6] = [
        ("a draft", |release| release["draft"] = json!(true)),
        ("a pre-release", |release| release["prerelease"] = json!(true)),
        ("a version that is not digits", |release| release["tag_name"] = json!("installer-v0.3.0-rc1")),
        ("a tag of another's", |release| release["tag_name"] = json!("installer-0.3.0")),
        ("another computer's file alone", |release| asset(release, &file("0.3.0"))["name"] = json!("Other.dmg")),
        ("a file outside the project's releases", |release| {
            asset(release, &file("0.3.0"))["browser_download_url"] = json!(format!("https://example.com/{}", file("0.3.0")))
        }),
    ];
    for (what, changed) in changes {
        h.github.state().listed.clear();
        h.github.publish_installer("0.2.10");
        h.github.publish_installer("0.3.0");
        change(&h, changed);
        // The one before it, which is out.
        assert_eq!(newer(&h), named("0.2.10"), "{what}");
    }
    assert!(h.github.state().refused.is_empty());
}

#[test]
fn never_names_a_file_the_project_did_not_sign() {
    for rule in [Rule::Accept, Rule::Require] {
        let h = Harness::start(Setup { update_rule: rule, ..Setup::default() });
        let signature = format!("{}.sig", file("0.2.10"));
        let sign = |name: &str, seed: &[u8; 32]| {
            let mut github = h.github.state();
            let data = github.files[&format!("installer-v0.2.10/{}", file("0.2.10"))].clone();
            github.files.insert(format!("installer-v0.2.10/{signature}"), FakeGithub::signature(name, &data, seed).into_bytes());
        };

        h.github.publish_installer("0.2.10");
        sign(&file("0.2.10"), &UPDATE_SEED);
        assert_eq!(newer(&h), named("0.2.10"));
        // Another key's signature.
        sign(&file("0.2.10"), &[7; 32]);
        refused(&h, "wrong");
        // The project's, of this very file under another version's name.
        sign(&file("0.2.8"), &UPDATE_SEED);
        refused(&h, "wrong");

        // A file GitHub gives no SHA-256 of.
        h.github.publish_installer("0.2.10");
        change(&h, |release| asset(release, &file("0.2.10"))["digest"] = Value::Null);
        refused(&h, "malformed");

        // None: as the rule says of any release.
        h.github.publish_installer("0.2.10");
        change(&h, |release| release["assets"].as_array_mut().unwrap().retain(|asset| asset["name"] != json!(signature)));
        match rule {
            Rule::Accept => assert_eq!(newer(&h), named("0.2.10")),
            Rule::Require => refused(&h, "missing"),
        }
    }
}

#[test]
fn says_when_github_does_not_answer() {
    let h = Harness::new();
    h.github.publish_installer("0.2.10");
    let failed = |said: &str| {
        let error = h.invoke("newer_installer", json!({})).expect_err("an answer");
        assert_eq!(error_type(&error), "download", "{error}");
        assert!(error["message"].as_str().unwrap().contains(said), "{error}");
    };
    // Too many requests from one address, as GitHub's API answers.
    h.github.state().api_status = Some(403);
    failed("403");
    h.github.state().api_status = None;
    let signature = format!("installer-v0.2.10/{}.sig", file("0.2.10"));
    let kept = h.github.state().files.remove(&signature).expect("the signature");
    failed("404");
    h.github.state().files.insert(signature, kept);
    h.github.state().listed.insert(0, json!({ "message": "Not a release" }));
    failed("do not read");
    h.github.state().listed.remove(0);
    assert_eq!(newer(&h), named("0.2.10"));
}
