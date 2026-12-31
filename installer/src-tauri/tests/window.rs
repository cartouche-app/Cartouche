//! The window's settings for Windows, in a file of their own: Tauri takes
//! the windows of tauri.windows.conf.json there, in the place of
//! tauri.conf.json's. A Mac cuts a window to what its menu bar and its Dock
//! leave, by itself. Windows opens it as tall as it asks, and where it
//! likes: on a 14-inch laptop, whose 1920 × 1080 screen Windows enlarges to
//! 150 %, the end of the page was under the taskbar. `ui/` looks at the
//! window opened, on both.

use std::path::Path;

use serde_json::Value;

fn window(file: &str) -> Value {
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join(file);
    let settings: Value = serde_json::from_str(&std::fs::read_to_string(&path).expect(file)).expect(file);
    let windows = settings["app"]["windows"].as_array().expect("windows");
    assert_eq!(windows.len(), 1, "{file}");
    windows[0].clone()
}

#[test]
fn windows_opens_the_same_window_whole_on_the_screen() {
    let mut windows = window("tauri.windows.conf.json");
    let own = windows.as_object_mut().expect("a window");
    assert_eq!(own.remove("center"), Some(Value::Bool(true)));
    // In the screen's pixels: Tauri counts the title bar at 31, its height
    // at 100 %, and it has 47 at 150 %.
    assert_eq!(own.remove("preventOverflow"), Some(serde_json::json!({ "width": 0, "height": 32 })));
    assert_eq!(windows, window("tauri.conf.json"), "not the same window on Windows");
}

/// Each file of the window's page, src/, of this KIND.
fn sources(kind: &str) -> Vec<(String, String)> {
    let mut places = vec![Path::new(env!("CARGO_MANIFEST_DIR")).join("../src")];
    let mut found = Vec::new();
    while let Some(place) = places.pop() {
        if place.is_dir() {
            places.extend(std::fs::read_dir(&place).expect("src").map(|entry| entry.expect("src").path()));
        } else if place.extension().is_some_and(|own| own == kind) {
            found.push((place.display().to_string(), std::fs::read_to_string(&place).expect("a file of the page")));
        }
    }
    found
}

/// The build writes WebKit's -webkit-backdrop-filter beside each
/// backdrop-filter by itself; a style that had both kept WebKit's alone. On
/// Windows, whose WebView2 reads the other one, the page behind a dialog
/// stayed as sharp as the dialog.
#[test]
fn a_blur_is_written_once_for_both_engines() {
    let styles = sources("css");
    assert!(styles.iter().any(|(_, style)| style.contains("backdrop-filter:")), "no blur found");
    for (file, style) in styles {
        assert!(!style.contains("-webkit-backdrop-filter"), "{file}: write backdrop-filter alone, the build adds the other");
    }
}

/// What the mouse clicks, the keyboard presses too: a button does by itself,
/// and a text by src/pressable.ts. Eleven texts did not: More details, Try
/// again, Revoke and the links of an error's advice among them.
#[test]
fn what_the_mouse_clicks_the_keyboard_presses() {
    let mut clicked = 0;
    for (file, page) in sources("tsx") {
        let line = |at: usize| format!("{file}:{}", page[..at].lines().count());
        for role in ["role=\"button\"", "role=\"link\""] {
            assert!(!page.contains(role), "{}: its own {role}: use pressable() or link()", line(page.find(role).unwrap_or(0)));
        }
        for (at, _) in page.match_indices("onClick=") {
            // The tag it is of: a type's argument, useState<string>, has a name before its <.
            let tag = page[..at]
                .rmatch_indices('<')
                .find(|(from, _)| page[..*from].ends_with([' ', '(']) && page[from + 1..].starts_with(char::is_alphabetic))
                .map(|(from, _)| page[from + 1..].split(|c: char| !c.is_alphanumeric()).next().unwrap_or_default());
            assert_eq!(tag, Some("button"), "{}: no button: use pressable() or link()", line(at));
            clicked += 1;
        }
    }
    assert!(clicked > 20, "only {clicked} buttons found");
}
