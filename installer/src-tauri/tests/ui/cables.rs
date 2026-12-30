//! The iPhone's cable: what the window says of the iPhones it finds, and
//! which one stays chosen as they are plugged in and out.

use std::time::{Duration, Instant};

use cartouche_installer_fakes::{FakeIphone, IphoneConfig};
use serde_json::json;

use super::{Fakes, Ui, js};

impl Ui {
    /// The short messages over the page, the newest first, each with its
    /// kind, once a new one is there and none of them is about to change:
    /// the window looks for the iPhones under the same one that says what it
    /// found.
    fn notices(&self) -> Vec<(String, String)> {
        let notices = self.step(
            r#"const all = () => [...document.querySelectorAll("[data-sonner-toast][data-removed=false]")];
            await __ui.waitFor(() => all().some((n) => !n.dataset.read) && all().every((n) => n.dataset.type !== "loading"), "a new message that stays");
            return all().map((n) => (n.dataset.read = "yes", [n.dataset.type, n.querySelector("[data-title]").textContent]));"#,
        );
        serde_json::from_value(notices).expect("each message's kind and words")
    }

    /// Clicks Refresh, and waits until the iPhones are listed and one of
    /// them, if the computer knows it, chosen: the messages then.
    fn refresh(&self, f: &Fakes) -> Vec<(String, String)> {
        let asked = f.usbmuxd.lists_asked();
        let label = self.t("common.refresh");
        self.click(&label);
        let start = Instant::now();
        while f.usbmuxd.lists_asked() == asked {
            assert!(start.elapsed() < Duration::from_secs(30), "Refresh never listed the iPhones");
            std::thread::sleep(Duration::from_millis(50));
        }
        let notices = self.notices();
        self.step(&format!("await __ui.waitFor(() => !__ui.find({0}).disabled, 'the end of the choice');", js(&label)));
        notices
    }

    /// What `doing` does, on a slow computer: each piece of React's work
    /// takes longer than it gives itself at a time, and the next one, like a
    /// timer, waits its turn while the person and the iPhone go on.
    fn slowly(&self, doing: impl FnOnce()) {
        self.step(
            "const [now, later, post, sleep] = [performance.now, setTimeout, MessagePort.prototype.postMessage, __ui.sleep];
            let late = 0;
            performance.now = () => now.call(performance) + (late += 10);
            window.setTimeout = (run, wait, ...values) => later(run, (wait || 0) + 300, ...values);
            MessagePort.prototype.postMessage = function (...message) { later(() => post.apply(this, message), 300); };
            __ui.sleep = (wait) => new Promise((done) => later(done, wait));
            __ui.quicken = () => {
              delete performance.now;
              window.setTimeout = later;
              MessagePort.prototype.postMessage = post;
              __ui.sleep = sleep;
            };",
        );
        doing();
        self.step("__ui.quicken();");
    }

    /// The name of the iPhone the window has chosen, if any.
    fn chosen(&self) -> Option<String> {
        let name = self.step("return document.querySelector('.device-card.active .device-name')?.textContent;");
        name.as_str().map(str::to_string)
    }
}

/// The window lists the iPhones once as it opens, and says once what it
/// found, on a dark page in a dark message; that there is none is no
/// success. The iPhone chosen is no longer once it is gone, and is again
/// once it is back; beside another the computer knows, it stays the one
/// the person chose.
pub fn plugged_and_unplugged(ui: &Ui, f: &Fakes) {
    let name = f.iphone.config().name.clone();
    let (found, none) = (("success".to_string(), ui.t("device.found_device")), ("info".to_string(), ui.t("device.no_devices_found")));
    ui.wait_text(&name);
    assert_eq!(ui.notices(), [found.clone()], "what the window says as it opens");
    assert_eq!(f.usbmuxd.lists_asked(), 1, "lists of the iPhones as the window opens");
    assert_eq!(ui.step("return document.querySelector('[data-sonner-toaster]').dataset.sonnerTheme;"), json!("dark"));

    // Refresh, as soon as the window shows the iPhone chosen.
    ui.slowly(|| {
        ui.click(&name);
        ui.wait_text(&ui.t("device.selected"));
        f.usbmuxd.unplug(&f.iphone);
        assert_eq!(ui.refresh(f)[0], none);
    });
    ui.wait_text(&ui.t("device.no_devices_found_period"));
    ui.wait_text(&ui.t("install.needs_both"));
    ui.step(&format!("await __ui.waitFor(() => !__ui.has({0}), 'no iPhone to install on');", js(&ui.t("install.not_installed"))));

    f.usbmuxd.plug(&f.iphone);
    assert_eq!(ui.refresh(f)[0], found);
    assert_eq!(ui.chosen().as_ref(), Some(&name), "the iPhone plugged in again");
    assert_eq!(f.iphone.state().pair_setups, 1, "asked to trust the computer again");

    let other = FakeIphone::new(IphoneConfig::iphone_17_pro(2));
    let its_name = other.config().name.clone();
    f.usbmuxd.plug(&other);
    ui.refresh(f);
    ui.click(&its_name);
    ui.step(&format!(
        "await __ui.waitFor(() => document.querySelector('.device-card.active .device-name')?.textContent === {0}, {0});",
        js(&its_name)
    ));
    ui.refresh(f);
    assert_eq!(ui.chosen(), Some(its_name), "the iPhone the person chose of the two");
    ui.no_raw_keys();
}
