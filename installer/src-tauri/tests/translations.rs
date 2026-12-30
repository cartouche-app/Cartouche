//! The window's texts: every text it names exists in English, and French,
//! Spanish and German have the same texts, with the same {{values}},
//! links and platforms. A missing one shows as its key in the window
//! (src/Installer.xcstrings, the window's String Catalog, which
//! src/catalog.ts gives i18next; an error's suggestions are a list, each
//! under its place: error.suggestions.trust.0).

use std::{collections::BTreeMap, path::Path};

use serde_json::Value;

fn catalog() -> Value {
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join("../src/Installer.xcstrings");
    serde_json::from_str(&std::fs::read_to_string(&path).expect("catalog")).expect("JSON")
}

/// LANGUAGE's texts, by key.
fn locale(language: &str) -> BTreeMap<String, Value> {
    catalog()["strings"]
        .as_object()
        .expect("strings")
        .iter()
        .filter_map(|(key, entry)| {
            let value = &entry["localizations"][language]["stringUnit"]["value"];
            value.is_string().then(|| (key.clone(), value.clone()))
        })
        .collect()
}

/// The {{values}} of a text, sorted.
fn values(text: &str) -> Vec<&str> {
    let mut found: Vec<&str> = text.split("{{").skip(1).filter_map(|rest| rest.split("}}").next()).collect();
    found.sort();
    found
}

/// What must stay the same between languages in a text.
fn shape(text: &str) -> (Vec<&str>, usize, Option<&str>) {
    let platform = text.strip_prefix("[platform::").and_then(|rest| rest.split(']').next());
    (values(text), text.matches("((link:").count(), platform)
}

/// The languages the window speaks besides English, with their names
/// for the messages (src/i18next.ts).
const LANGUAGES: [(&str, &str); 3] = [("fr", "French"), ("es", "Spanish"), ("de", "German")];

#[test]
fn every_language_has_every_english_text_with_the_same_values() {
    let en = locale("en");
    for (code, name) in LANGUAGES {
        let other = locale(code);
        let missing: Vec<&String> = en.keys().filter(|k| !other.contains_key(*k)).collect();
        let extra: Vec<&String> = other.keys().filter(|k| !en.contains_key(*k)).collect();
        assert!(missing.is_empty(), "{name} lacks {missing:?}");
        assert!(extra.is_empty(), "{name} has texts English has not: {extra:?}");
        for (key, english) in &en {
            match (english, &other[key]) {
                (Value::String(e), Value::String(o)) => {
                    assert_eq!(shape(e), shape(o), "{name}, {key}: {e:?} / {o:?}");
                    assert!(!o.trim().is_empty(), "{key} is empty in {name}");
                }
                (Value::Array(e), Value::Array(o)) => {
                    assert_eq!(e.len(), o.len(), "{name}, {key}: not as many suggestions");
                    for (e, o) in e.iter().zip(o) {
                        let (e, o) = (e.as_str().unwrap(), o.as_str().unwrap());
                        assert_eq!(shape(e), shape(o), "{name}, {key}: {e:?} / {o:?}");
                    }
                }
                _ => panic!("{name}, {key}: not the same kind of text in both"),
            }
        }
    }
}

#[test]
fn the_window_offers_every_language() {
    let i18next = std::fs::read_to_string(Path::new(env!("CARGO_MANIFEST_DIR")).join("../src/i18next.ts")).expect("i18next.ts");
    for code in ["en"].into_iter().chain(LANGUAGES.iter().map(|(code, _)| *code)) {
        assert!(i18next.contains(&format!("[\"{code}\", ")), "src/i18next.ts does not offer {code}");
    }
    let mut locales: Vec<String> = catalog()["strings"]
        .as_object()
        .expect("strings")
        .values()
        .flat_map(|entry| entry["localizations"].as_object().expect("localizations").keys().cloned())
        .collect();
    locales.sort();
    locales.dedup();
    assert_eq!(locales.len(), LANGUAGES.len() + 1, "a language the test does not check: {locales:?}");
}

/// The Windows setup speaks them too, by NSIS's names for them: it takes
/// Windows' own language, or English, the first, when it does not have it.
/// On Windows, Tauri takes tauri.windows.conf.json's list in the place of
/// tauri.conf.json's.
#[test]
fn the_windows_setup_speaks_every_language() {
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join("tauri.windows.conf.json");
    let settings: Value = serde_json::from_str(&std::fs::read_to_string(&path).expect("tauri.windows.conf.json")).expect("JSON");
    let setup: Vec<&str> = settings["bundle"]["windows"]["nsis"]["languages"]
        .as_array()
        .expect("the setup's languages")
        .iter()
        .filter_map(Value::as_str)
        .collect();
    assert_eq!(setup.first(), Some(&"English"), "the setup's language without the player's");
    for (_, name) in LANGUAGES {
        // Spanish has two in NSIS: SpanishInternational is Spain's Windows.
        assert!(setup.iter().any(|language| language.starts_with(name)), "the setup does not speak {name}: {setup:?}");
    }
    assert_eq!(setup.len(), LANGUAGES.len() + 1, "{setup:?}");
}

/// Every key the frontend names literally: t("…"), the operations' keys,
/// and the errors' suggestions and explanations.
fn keys_used() -> Vec<(String, String)> {
    let src = Path::new(env!("CARGO_MANIFEST_DIR")).join("../src");
    let mut found = Vec::new();
    let mut stack = vec![src];
    while let Some(dir) = stack.pop() {
        for entry in std::fs::read_dir(&dir).expect("src").flatten() {
            let path = entry.path();
            if path.is_dir() {
                stack.push(path);
                continue;
            }
            let name = path.file_name().unwrap().to_string_lossy().to_string();
            if !(name.ends_with(".ts") || name.ends_with(".tsx")) {
                continue;
            }
            let text = std::fs::read_to_string(&path).expect("source");
            for (opening, after) in [
                ("t(\"", ""),
                ("Key: \"", ""),
                ("\"error.suggestions.", "error.suggestions."),
                ("\"error.explanations.", "error.explanations."),
            ] {
                for (at, _) in text.match_indices(opening) {
                    // t( alone, not split( or emit(.
                    if opening.starts_with('t')
                        && text[..at].chars().last().is_some_and(|c| c.is_alphanumeric() || c == '_' || c == '.')
                    {
                        continue;
                    }
                    let rest = &text[at + opening.len()..];
                    let key: String = rest.chars().take_while(|c| *c != '"').collect();
                    if key.chars().all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '_' || c == '.') {
                        found.push((format!("{after}{key}"), name.clone()));
                    }
                }
            }
        }
    }
    found
}

#[test]
fn every_text_the_window_names_exists() {
    let en = locale("en");
    let used = keys_used();
    assert!(used.len() > 100, "found only {} keys: the scan is broken", used.len());
    let missing: Vec<&(String, String)> = used
        .iter()
        .filter(|(key, _)| !en.contains_key(key) && !en.keys().any(|k| k.starts_with(&format!("{key}."))))
        .collect();
    assert!(missing.is_empty(), "named in the window, missing from Installer.xcstrings: {missing:?}");
}
