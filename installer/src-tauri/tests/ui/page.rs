//! What every scenario first checks of the window as it opened, in its own
//! language: whole on the screen, dark, its header in one row; and what the
//! ones that go wrong check of an error.

use serde_json::json;
use tauri::Manager;

use super::{Ui, js};

impl Ui {
    pub fn opened_well(&self) {
        self.whole_on_the_screen();
        self.dark();
        self.header_in_a_row();
    }

    /// What the window shows is all on the screen, clear of the taskbar, the
    /// menu bar and the Dock: a dialog's buttons and the page's end, once
    /// scrolled to, are where a person sees them and clicks.
    fn whole_on_the_screen(&self) {
        let window = self.handle.get_webview_window("main").expect("the window");
        let screen = window.current_monitor().expect("the screens").expect("the window's screen");
        let (area, at) = (screen.work_area(), window.inner_position().expect("the window's place"));
        let size = window.inner_size().expect("the window's size");
        let (right, bottom) = (at.x + size.width as i32, at.y + size.height as i32);
        assert!(
            at.x >= area.position.x
                && at.y >= area.position.y
                && right <= area.position.x + area.size.width as i32
                && bottom <= area.position.y + area.size.height as i32,
            "the window shows {size:?} at {at:?}, on a screen that leaves it {:?} at {:?}",
            area.size,
            area.position,
        );
    }

    /// The page says it is dark, for what the webview draws of its own:
    /// Windows drew a white scroll bar beside it.
    fn dark(&self) {
        assert_eq!(self.step("return getComputedStyle(document.documentElement).colorScheme;"), "dark", "the page's scroll bar");
    }

    /// The Installer's name stands on one line, and its version apart from
    /// the buttons, whatever the language: in Spanish the name took two
    /// lines, and the version touched Settings.
    fn header_in_a_row(&self) {
        let title = self.t("app.title");
        self.step(&format!("await __ui.waitFor(() => document.querySelector('.title').textContent === {0}, {0});", js(&title)));
        let header = self.step(
            r#"const name = document.createRange();
            name.selectNodeContents(document.querySelector(".title"));
            const box = (selector) => document.querySelector(selector).getBoundingClientRect();
            const page = document.documentElement;
            return {
              lines: new Set([...name.getClientRects()].map((line) => line.top)).size,
              apart: box(".header-actions").left - box(".version-pill").right,
              past: page.scrollWidth - page.clientWidth,
            };"#,
        );
        assert_eq!(header["lines"], 1, "the lines of \"{title}\"");
        assert!(header["apart"].as_f64().expect("a distance") >= 8.0, "between the version and the buttons: {header}");
        assert_eq!(header["past"], 0, "the page wider than its window");
    }

    /// What an error says in its own words, in the dialog, is all in sight:
    /// no line goes past the side of its box. On a Mac with a mouse, the
    /// box's scroll bar was drawn over the line.
    pub fn error_lines_in_sight(&self) {
        let past = self.step(
            r#"const boxes = [...document.querySelectorAll("[role=dialog] pre")];
            if (!boxes.length) throw new Error("no error in its own words");
            return boxes.filter((box) => box.scrollWidth > box.clientWidth).map((box) => box.textContent);"#,
        );
        assert_eq!(past, json!([]), "lines past the side of their box");
    }
}
