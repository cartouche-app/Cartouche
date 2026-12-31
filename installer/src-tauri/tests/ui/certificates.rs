//! The account's certificates and App IDs, from the window's settings: what
//! is asked before a certificate is revoked, and what the two pages say, and
//! let the person do, when Apple does not answer.

use cartouche_installer_fakes::apple::Failure;

use super::{EMAIL, Fakes, PASSWORD, Ui, js};

impl Ui {
    /// Opens a page of the settings, `certificates` or `app_ids`, which takes
    /// their place. Known by its title: a dialog may already be over it, when
    /// Apple does not answer.
    pub(super) fn open_from_settings(&self, page: &str) {
        let button = self.t(&format!("app.{page}"));
        self.click(&self.t("app.settings"));
        self.wait_text(&button);
        self.click(&button);
        self.step(&format!(
            "await __ui.waitFor(() => [...document.querySelectorAll('.modal h2')].some((h) => h.textContent === {0}), {0});",
            js(&self.t(&format!("{page}.manage")))
        ));
    }

    /// Waits until the page says this, its list loaded or not.
    fn wait_page(&self, text: &str) {
        self.step(&format!("await __ui.waitFor(() => document.querySelector('.modal').textContent.includes({0}), {0});", js(text)));
    }

    /// Clicks the page's own Refresh: the step of the iPhone, behind it, has
    /// another.
    fn refresh_page(&self) {
        self.step(&format!(
            "const refresh = () => [...document.querySelectorAll('.modal button')].find((b) => b.textContent === {});
            (await __ui.waitFor(() => refresh() && !refresh().disabled && refresh(), 'an enabled Refresh')).click();",
            js(&self.t("common.refresh"))
        ));
    }

    /// Waits until the page lists the certificates of these machines, in
    /// this order.
    pub(super) fn wait_machines(&self, machines: &[&str]) {
        self.step(&format!(
            "const all = () => [...document.querySelectorAll('.certificate-table tbody td:nth-child(3)')].map((c) => c.textContent);
            await __ui.waitFor(() => JSON.stringify(all()) === {0}, {0});",
            js(&serde_json::to_string(machines).expect("machines"))
        ));
    }
}

/// Revoke asks first, by the certificate's name: the apps signed with it,
/// Cartouche among them, stop opening. And a page Apple did not answer says
/// so, where it stayed on "Loading", and loads when the person tries again.
pub fn asked_before_a_revocation(ui: &Ui, f: &Fakes) {
    ui.type_into(&ui.t("apple_id.email_placeholder"), EMAIL);
    ui.type_into("password", PASSWORD);
    ui.click(&ui.t("apple_id.login"));
    ui.wait_text(&ui.t("apple_id.two_factor_title"));
    ui.type_into(&ui.t("apple_id.verification_placeholder"), &f.code);
    ui.click(&ui.t("apple_id.submit"));
    ui.wait_text(&ui.t("apple_id.logged_in_as"));
    f.apple.add_foreign_certificate(EMAIL, "Cartouche");
    f.apple.add_foreign_certificate(EMAIL, "SideStore");
    let at_apple = || f.apple.with_account(EMAIL, |a| a.team.certificates.iter().map(|c| c.machine_name.clone()).collect::<Vec<_>>());

    f.apple.fail_next("listAllDevelopmentCerts", Failure::Http(503));
    ui.open_from_settings("certificates");
    ui.wait_dialogs(2);
    ui.error_lines_in_sight();
    ui.capture("certificates-failed", ".modal");
    ui.close_dialog();
    ui.wait_dialogs(1);
    ui.wait_page(&ui.t("certificates.failed_load"));
    ui.refresh_page();
    ui.wait_machines(&["Cartouche", "SideStore"]);

    let revoke = "document.querySelector('.certificate-table tbody .cert-item-revoke').click();";
    ui.step(revoke);
    ui.wait_text(&ui.t_with("certificates.revoke_question", &[("name", "Cartouche")]));
    ui.wait_text(&ui.t("certificates.revoke_message"));
    ui.capture("certificates-question", ".modal");
    ui.click(&ui.t("dialog.cancel"));
    ui.wait_dialogs(1);
    assert_eq!(at_apple(), ["Cartouche", "SideStore"], "revoked without the person's yes");

    ui.step(revoke);
    ui.wait_dialogs(2);
    ui.click(&ui.t("dialog.confirm"));
    ui.wait_machines(&["SideStore"]);
    assert_eq!(at_apple(), ["SideStore"]);
    ui.close_dialog();
    ui.wait_dialogs(0);

    f.apple.fail_next("listAppIds", Failure::Http(503));
    ui.open_from_settings("app_ids");
    ui.wait_dialogs(2);
    ui.close_dialog();
    ui.wait_dialogs(1);
    ui.wait_page(&ui.t("app_ids.failed_load"));
    ui.refresh_page();
    ui.wait_page(&ui.t("app_ids.none_found"));
    assert_eq!(f.apple.failures_left(), Vec::<String>::new());
    ui.no_raw_keys();
}
