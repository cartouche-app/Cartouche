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
