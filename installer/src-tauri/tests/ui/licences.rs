//! The licences of what the installer is built with, from the window's
//! settings, which app/licences/collect.py gathers as the window is built
//! (docs/decisions/271.md).

use super::{Fakes, Ui, js};

impl Ui {
    /// Clicks the row of the work NAME, whatever its version.
    fn open_licence(&self, name: &str) {
        self.step(&format!(
            "const row = () => [...document.querySelectorAll('.licence-row')].find((r) => r.querySelector('.licence-name').firstChild.data === {0});
            (await __ui.waitFor(row, 'the work ' + {0})).click();",
            js(name)
        ));
    }
}

/// The installer's own licence and the way to its source code, then each
/// work it is built with: one opens with its text over the list, which is
/// still there once it closes.
pub fn read(ui: &Ui, _: &Fakes) {
    let title = ui.t("licences.title");
    ui.click(&ui.t("app.settings"));
    ui.wait_text(&title);
    ui.capture("settings", ".modal");
    ui.click(&title);
    ui.wait_text(&ui.t("licences.works"));
    ui.wait_dialogs(1);
    ui.capture("list", ".modal");

    let without = ui.step(
        "const rows = [...document.querySelectorAll('.licence-row')];
        if (rows.length < 200) throw new Error('only ' + rows.length + ' works');
        return rows.filter((row) => !row.lastChild.textContent.trim()).map((row) => row.textContent);",
    );
    assert_eq!(without, serde_json::json!([]), "works without a licence");

    ui.step(&format!(
        "[...document.querySelectorAll('.modal [role=link]')].find((link) => link.textContent === {}).click();",
        js(&ui.t("licences.source"))
    ));
    assert_eq!(ui.opened(), ["https://github.com/cartouche-app/Cartouche"]);

    // One of the crates, the window's own packages, what no package manager
    // names, and the installer itself, under its name in this language.
    for (work, says) in [
        ("idevice", "Jackson Coxson"),
        ("react", "Meta Platforms"),
        ("Font Awesome Free", "creativecommons.org/licenses/by/4.0"),
        (&ui.t("app.title"), "Cartouche contributors"),
    ] {
        ui.open_licence(work);
        ui.wait_dialogs(2);
        ui.wait_text(says);
        ui.error_lines_in_sight();
        if work == "idevice" {
            ui.wait_text("Permission is hereby granted, free of charge");
            ui.capture("one", ".modal");
        }
        ui.close_dialog();
        ui.wait_dialogs(1);
        ui.wait_text(&ui.t("licences.works"));
        assert!(!ui.has_text(says), "the licence of {work} is still there");
    }
    ui.no_raw_keys();
    ui.close_dialog();
    ui.wait_dialogs(0);
}
