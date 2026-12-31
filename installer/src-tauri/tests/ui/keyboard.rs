//! The window without a mouse: what the keyboard presses, and where it is
//! once a dialog opens, then closes.

use std::time::Duration;

use cartouche_installer_fakes::apple::Failure;

use super::{EMAIL, Fakes, PASSWORD, Ui, VERSION, js};

const ISSUES: &str = "https://github.com/cartouche-app/Cartouche/issues";

impl Ui {
    /// Goes to a text that acts as a button or a link, by the first words
    /// it says, and presses KEY there: the last of the page, the one of the
    /// dialog in front.
    fn press(&self, label: &str, key: &str) {
        self.step(&format!(
            "const all = () => [...document.querySelectorAll('[role=button], [role=link]')].filter((b) => b.textContent.trim().startsWith({0}));
            const text = await __ui.waitFor(() => all().pop(), {0});
            text.focus();
            if (document.activeElement !== text) throw new Error('the keyboard does not reach ' + {0});",
            js(label)
        ));
        self.key(key);
    }

    /// Presses KEY where the keyboard is.
    fn key(&self, key: &str) {
        self.step(&format!(
            "document.activeElement.dispatchEvent(new KeyboardEvent('keydown', {{ key: {}, bubbles: true, cancelable: true }}));",
            js(key)
        ));
    }

    /// Presses a real button as the keyboard does: it goes there first.
    fn go_and_click(&self, label: &str) {
        self.step(&format!("const button = await __ui.waitFor(() => __ui.find({0}), {0}); button.focus(); button.click();", js(label)));
    }

    /// What a screen reader calls the dialog the keyboard is in, if it is in
    /// one: its title.
    fn keyboard_in(&self) -> Option<String> {
        let title = self.step(
            "const dialog = document.activeElement.closest('[role=dialog]');
            if (!dialog) return null;
            const title = document.getElementById(dialog.getAttribute('aria-labelledby'));
            if (!title || !dialog.contains(title)) throw new Error('a dialog without a name');
            return title.textContent;",
        );
        title.as_str().map(str::to_string)
    }

    /// The words of what the keyboard is on.
    fn keyboard_on(&self) -> String {
        let words = self.step("return document.activeElement.textContent.trim();");
        words.as_str().unwrap_or_default().to_string()
    }
}

/// Enter and Space press what the mouse clicks, on every text that is no
/// real button. A dialog takes the keyboard as it opens and gives it back
/// as it closes, and Escape closes the one in front, never those behind it.
pub fn without_a_mouse(ui: &Ui, f: &Fakes) {
    // Try again, once GitHub answers.
    f.usbmuxd.plug(&f.iphone);
    f.usbmuxd.release_lists();
    ui.click(&ui.t("common.refresh"));
    ui.wait_text(&f.iphone.config().name);
    ui.wait_text(&ui.t("install.release_failed"));
    f.github.state().source_status = None;
    f.github.state().api_status = None;
    ui.press(&ui.t("common.retry"), "Enter");
    ui.wait_text(&ui.t_with("install.latest", &[("version", VERSION)]));

    ui.click(&f.iphone.config().name);
    ui.wait_text(&ui.t("device.selected"));
    ui.type_into(&ui.t("apple_id.email_placeholder"), &format!("{EMAIL} "));
    ui.type_into("password", PASSWORD);
    ui.click(&ui.t("apple_id.login"));
    // The code is typed as soon as it is asked for, with its space or without.
    let code = ui.t("apple_id.verification_placeholder");
    ui.wait_text(&ui.t("apple_id.two_factor_title"));
    // The page behind a dialog is blurred, on Windows as on a Mac.
    let blur = ui.step("return getComputedStyle(document.querySelector('.modal-container')).backdropFilter;");
    assert!(blur.as_str().is_some_and(|blur| blur.starts_with("blur(")), "the page behind the dialog: {blur}");
    ui.step(&format!("await __ui.waitFor(() => document.activeElement.placeholder === {}, 'the cursor in the field of the code');", js(&code)));
    ui.type_into(&code, &format!("{} {}", &f.code[..3], &f.code[3..]));
    ui.click(&ui.t("apple_id.submit"));
    ui.wait_text(&ui.t("apple_id.logged_in_as"));
    ui.wait_dialogs(0);

    // The settings, whose field of a server of one's own takes the keyboard
    // for itself; a list open there; and back to their button.
    let settings = ui.t("app.settings");
    ui.go_and_click(&settings);
    ui.wait_dialogs(1);
    assert_eq!(ui.keyboard_in().as_ref(), Some(&settings));
    let list = |open: bool| format!("await __ui.waitFor(() => !!document.querySelector('.dropdown-menu') === {open}, 'the list: {open}');");
    ui.step("const list = document.querySelector('.dropdown-toggle'); list.focus(); list.click();");
    ui.step(&list(true));
    ui.key("Escape");
    ui.step(&list(false));
    assert_eq!(ui.keyboard_in().as_ref(), Some(&settings), "the list alone closes");
    ui.key("Escape");
    ui.wait_dialogs(0);
    assert_eq!((ui.keyboard_in(), ui.keyboard_on()), (None, settings));

    // Escape on the question before a revocation closes it alone.
    f.apple.add_foreign_certificate(EMAIL, "Cartouche");
    f.apple.add_foreign_certificate(EMAIL, "SideStore");
    let at_apple = || f.apple.with_account(EMAIL, |a| a.team.certificates.iter().map(|c| c.machine_name.clone()).collect::<Vec<_>>());
    ui.open_from_settings("certificates");
    ui.wait_machines(&["Cartouche", "SideStore"]);
    let revoke = ui.t("certificates.revoke");
    ui.press(&revoke, " ");
    ui.wait_dialogs(2);
    assert_eq!(ui.keyboard_in(), Some(ui.t_with("certificates.revoke_question", &[("name", "SideStore")])));
    ui.key("Escape");
    ui.wait_dialogs(1);
    assert_eq!((ui.keyboard_in(), ui.keyboard_on()), (Some(ui.t("certificates.manage")), revoke.clone()));
    assert_eq!(at_apple(), ["Cartouche", "SideStore"], "revoked by Escape");

    // What went wrong, its report and where to send it.
    f.apple.fail_next("revokeDevelopmentCert", Failure::Http(503));
    ui.press(&revoke, "Enter");
    ui.wait_dialogs(2);
    ui.go_and_click(&ui.t("dialog.confirm"));
    ui.wait_text(&ui.t_with("error.title", &[("msg", &ui.t("certificates.failed_revoke"))]));
    ui.press(&ui.t("common.more_details"), "Enter");
    ui.step("await __ui.waitFor(() => document.querySelector('.error-details'), 'the report');");
    let support = ui.t("error.support_message");
    ui.press(support.split("<issues>").nth(1).and_then(|rest| rest.split('<').next()).expect("the link's words"), "Enter");
    assert_eq!(ui.opened(), [ISSUES]);
    ui.key("Escape");
    ui.wait_dialogs(1);
    ui.key("Escape");
    ui.wait_dialogs(0);
    assert_eq!(at_apple(), ["Cartouche", "SideStore"]);

    // The same of an install, and a link of its advice.
    f.apple.fail_next("addDevice", Failure::Developer(5405, "Your development team has reached the maximum number of devices.".into()));
    let install = ui.t_with("install.button", &[("version", VERSION)]);
    ui.go_and_click(&install);
    ui.wait_text(&ui.t("operation.failed"));
    ui.press(&ui.t("common.more_details"), " ");
    ui.wait_text("Developer error 5405");
    let advice = ui.texts["error"]["suggestions"]["max_devices"][1].as_str().expect("the advice").to_string();
    let link = advice.split("((link:").nth(1).and_then(|rest| rest.split("))").next()).expect("its link");
    let (address, words) = link.rsplit_once(':').expect("its words");
    ui.press(words, "Enter");
    assert_eq!(ui.opened(), [ISSUES, address]);
    ui.key("Escape");
    ui.wait_dialogs(0);

    // As many certificates as Apple allows: which one goes is chosen by its
    // box. Escape does not answer for the person.
    ui.go_and_click(&install);
    ui.wait_text(&ui.t("apple_id.max_certs_title"));
    ui.press(&ui.t("apple_id.choose_what_to_revoke"), " ");
    ui.capture("certificates-choice", ".modal.size-fit:has(.certs-list)");
    ui.step(
        "const boxes = () => [...document.querySelectorAll('.certs-list input[type=checkbox]')];
        await __ui.waitFor(() => boxes().length === 2 && boxes().every((b) => b.checked), 'two boxes, checked');
        if (!boxes()[1].labels[0]?.textContent.includes('SideStore')) throw new Error('the box has no name');
        boxes()[1].focus();
        if (document.activeElement !== boxes()[1]) throw new Error('the keyboard does not reach the box');
        boxes()[1].click();
        await __ui.waitFor(() => !boxes()[1].checked && boxes()[0].checked, 'one box checked');",
    );
    ui.key("Escape");
    std::thread::sleep(Duration::from_millis(300));
    ui.wait_dialogs(2);
    ui.click(&ui.t("apple_id.continue"));
    ui.wait_text(&ui.t("operations.install_success_title"));
    assert_eq!(f.installed().as_deref(), Some(VERSION));
    assert_eq!(at_apple(), ["SideStore", "Cartouche"], "the box left checked was the first");
    ui.key("Escape");
    ui.wait_dialogs(0);
    assert_eq!(f.apple.failures_left(), Vec::<String>::new());
    ui.no_raw_keys();
}
