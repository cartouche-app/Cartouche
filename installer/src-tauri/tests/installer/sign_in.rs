//! Signing in with the Apple ID: the password, the code, the anisette
//! machine, what the installer keeps, and every refusal Apple gives.

use std::{sync::Arc, time::Duration};

use cartouche_installer_lib::anisette::SERVERS;
use serde_json::{Value, json};
use tokio::sync::Barrier;

use crate::harness::*;

fn with_account(change: impl FnOnce(&mut AccountConfig)) -> Setup {
    let mut setup = Setup::default();
    change(&mut setup.account);
    setup
}

#[test]
fn says_when_the_password_is_wrong() {
    let h = Harness::new();
    let error = h.sign_in_as(EMAIL, "Wrong-Horse-8", true).expect_err("signed in");
    assert_eq!(error_type(&error), "auth", "{error}");
    assert!(error["message"].as_str().unwrap().contains("-22406"), "{error}");
    assert_eq!(h.invoke("logged_in_as", json!({})), Ok(Value::Null));
    assert!(h.events("2fa-required").is_empty());
    assert_eq!(h.keychain.password(&h.keyring_service, EMAIL), None);
    assert!(h.saved_ids().is_empty());

    h.sign_in(false).expect("the right password");
}

#[test]
fn asks_for_the_code_again_after_a_wrong_one() {
    let h = Harness::new();
    h.type_codes(&["135791"]);
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    let asked = h.events("2fa-required");
    assert_eq!(asked.len(), 2, "{asked:?}");
    assert_eq!(asked[0]["lastError"], Value::Null);
    assert!(asked[1]["lastError"].as_str().unwrap_or("").contains("-21669"), "{asked:?}");
}

/// The code reaches the installer even when it comes at the instant another
/// thread holds Tauri's event listeners, as when the installer logs a line
/// or starts listening for something: Tauri then sets an event aside until
/// a later one that has a listener in Rust, which may never come. The code
/// went as an event, lost that way the sign-in waited two minutes and
/// failed (seen in the window's tests on Windows). It goes by a command.
#[test]
fn takes_the_code_while_tauris_event_listeners_are_busy() {
    let h = Harness::new();
    h.answer_by_hand();
    // A code with no question: nothing takes it.
    assert!(!h.type_code_now("135791"));

    let signing_in = h.sign_in_later(EMAIL, PASSWORD, false);
    wait_until("the code asked", || h.events("2fa-required").len() == 1);
    {
        let _held = h.hold_event_listeners();
        assert!(h.type_code_now(&h.account.code), "the installer was not waiting for the code");
    }
    signing_in.wait_for(Duration::from_secs(20)).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.invoke("logged_in_as", json!({})), Ok(json!(EMAIL)));
    assert_eq!(h.events("2fa-required").len(), 1);
}

/// Cancel, in the window that asks for the code: the sign-in ends there, as
/// cancelled and not as a failure, with nothing kept but the machine Apple
/// took, which the next sign-in goes on with.
#[test]
fn ends_the_sign_in_when_the_person_cancels_the_code() {
    let h = Harness::new();
    h.answer_by_hand();
    // Nothing to cancel yet.
    assert!(!h.cancel_code_now());

    let signing_in = h.sign_in_later(EMAIL, &h.account.password, true);
    wait_until("the code asked", || h.events("2fa-required").len() == 1);
    assert!(h.cancel_code_now(), "the installer was not waiting for the code");
    let error = signing_in.wait_for(Duration::from_secs(20)).expect_err("signed in without a code");
    assert_eq!(error_type(&error), "canceled", "{error}");
    assert_eq!(h.invoke("logged_in_as", json!({})), Ok(Value::Null));
    assert_eq!(h.keychain.password(&h.keyring_service, EMAIL), None);
    assert!(h.saved_ids().is_empty());
    assert!(!h.type_code_now(&h.account.code), "a code taken once the sign-in ended");

    let signing_in = h.sign_in_later(EMAIL, &h.account.password, true);
    wait_until("the code asked again", || h.events("2fa-required").len() == 2);
    assert!(h.type_code_now(&h.account.code), "the installer was not waiting for the code");
    signing_in.wait_for(Duration::from_secs(20)).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.invoke("logged_in_as", json!({})), Ok(json!(EMAIL)));
    assert_eq!(h.anisette.state().provisionings, 1, "a new machine after Cancel");
}

/// No code typed in the time the sign-in waits for one: an error of its own,
/// which the window explains in the player's language (errors.tsx).
#[test]
fn says_when_no_code_was_typed() {
    let h = Harness::start(Setup { code_wait: Some(Duration::from_millis(300)), ..Setup::default() });
    h.answer_by_hand();
    let error = h.sign_in(false).expect_err("signed in without a code");
    assert_eq!(error_type(&error), "no_code", "{error}");
    assert_eq!(h.events("2fa-required").len(), 1);
    assert!(!h.type_code_now(&h.account.code), "a code taken once the sign-in ended");
}

#[test]
fn signs_in_without_a_code_when_two_factor_is_off() {
    let h = Harness::start(with_account(|a| a.two_factor = TwoFactor::Off));
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert!(h.events("2fa-required").is_empty());
}

#[test]
fn signs_in_with_a_code_by_text_message() {
    let h = Harness::start(with_account(|a| a.two_factor = TwoFactor::Sms));
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    let asked = h.events("2fa-required");
    assert_eq!(asked.len(), 1, "{asked:?}");
    assert_eq!(asked[0]["sms"], true);
    assert!(h.apple.log().iter().any(|l| l.contains("verified by text message")), "{}", h.report());
}

#[test]
fn signs_in_with_the_apple_id_typed_in_capitals() {
    let h = Harness::new();
    h.sign_in_as("Camille.Testeur@Example.COM", PASSWORD, true).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.invoke("logged_in_as", json!({})), Ok(json!(EMAIL)));
}

#[test]
fn says_when_the_account_is_locked() {
    let h = Harness::start(with_account(|a| a.locked = true));
    let error = h.sign_in(false).expect_err("signed in to a locked account");
    assert_eq!(error_type(&error), "account_locked", "{error}");
}

#[test]
fn says_when_the_account_is_under_18() {
    let h = Harness::start(with_account(|a| a.underage = true));
    h.publish_cartouche();
    let error = h
        .sign_in(false)
        .and_then(|_| h.select_device())
        .and_then(|_| h.install())
        .expect_err("installed with an under-18 account");
    assert_eq!(error_type(&error), "underage", "{error}");
}

#[test]
fn says_when_the_anisette_server_is_down() {
    let h = Harness::new();
    h.anisette.state().down = true;
    let error = h.sign_in(false).expect_err("signed in without anisette");
    assert_eq!(error_type(&error), "anisette", "{error}");

    h.anisette.state().down = false;
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
}

#[test]
fn says_when_the_anisette_server_is_not_one() {
    let h = Harness::new();
    let error = h
        .invoke(
            "login_new",
            json!({
                "email": EMAIL,
                "password": PASSWORD,
                // The person typed the address of something else.
                "anisetteServer": h.apple.proxy_url().trim_end_matches("/?url="),
                "saveCredentials": false,
            }),
        )
        .expect_err("signed in through a server that is not anisette");
    assert_eq!(error_type(&error), "anisette", "{error}");
}

#[test]
fn asks_for_the_code_once_on_this_computer() {
    let mut h = Harness::new();
    h.sign_in(false).expect("sign-in");
    h.invoke("invalidate_account", json!({})).expect("sign out");
    assert_eq!(h.invoke("logged_in_as", json!({})), Ok(Value::Null));
    h.sign_in(false).expect("sign-in again");
    h.restart();
    h.sign_in(false).expect("sign-in after a restart");
    // One anisette machine, trusted once: Apple sees one computer.
    assert_eq!(h.events("2fa-required").len(), 1, "asked again");
    assert_eq!(h.anisette.state().provisionings, 1);
    assert_eq!(h.apple.with_account(EMAIL, |a| a.trusted_machines.len()), 1);
}

#[test]
fn provisions_again_when_the_anisette_server_forgot_the_machine() {
    let h = Harness::new();
    h.sign_in(false).expect("sign-in");
    h.anisette.state().forget_next = true;
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.anisette.state().provisionings, 2);
}

#[test]
fn forgets_the_anisette_machine_on_reset() {
    let h = Harness::new();
    h.sign_in(false).expect("sign-in");
    assert!(h.keychain.get(&h.keyring_service, ANISETTE_STATE_KEY).is_some());
    assert_eq!(h.invoke("reset_anisette_state", json!({})), Ok(json!(true)));
    assert_eq!(h.keychain.get(&h.keyring_service, ANISETTE_STATE_KEY), None);
    assert_eq!(h.invoke("reset_anisette_state", json!({})), Ok(json!(false)));

    // A new machine: provisioned, and the code asked again.
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.anisette.state().provisionings, 2);
    assert_eq!(h.events("2fa-required").len(), 2);
}

/// Without the app's name, Apple refuses a sign-in since 25 December 2026, as
/// if the account were unknown (docs/decisions/248.md): no sign-in got
/// through.
#[test]
fn names_the_app_in_every_request_of_a_sign_in() {
    for two_factor in [TwoFactor::TrustedDevice, TwoFactor::Sms] {
        let h = Harness::start(with_account(|a| a.two_factor = two_factor));
        h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
        assert_eq!(h.events("2fa-required").len(), 1);
        assert_eq!(h.apple.state().nameless, [""; 0], "{two_factor:?}");
    }
}

/// Apple refuses many new anisette machines since 22 December 2026, at the
/// sign-in's first request (docs/decisions/245.md): the player got its error,
/// and had to reset the anisette state and sign in again until it took one.
#[test]
fn signs_in_with_another_machine_when_apple_refuses_one() {
    let mut h = Harness::new();
    h.apple.refuse_next_machines(20);
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert!((17..=20).contains(&h.apple.machine_refusals()), "{}", h.report());
    // A code for the one Apple took alone.
    assert_eq!(h.events("2fa-required").len(), 1);

    // That one is kept, and serves again, from the server that made it.
    let machine = h.kept_machine().expect("no machine kept");
    h.restart();
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.kept_machine(), Some(machine));
    assert_eq!(h.events("2fa-required").len(), 1, "asked again");
}

/// Thirteen new machines in fourteen are refused on 25 December
/// (docs/decisions/248.md): one after the other, they would keep the player
/// waiting. Here no server makes its machine before all four are asked.
#[test]
fn every_server_makes_a_machine_at_once_when_apple_refuses_one() {
    let h = Harness::new();
    h.sign_in(false).expect("sign-in");
    assert_eq!(h.machines_made(), [1, 0, 0, 0], "more than one while Apple refuses none");
    h.apple.refuse_known_machines();
    let together = Arc::new(Barrier::new(SERVERS.len()));
    for server in std::iter::once(&h.anisette).chain(&h.other_anisettes) {
        server.state().together = Some(together.clone());
    }
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.apple.machine_refusals(), 1);
    assert_eq!(h.events("2fa-required").len(), 2);
}

#[test]
fn signs_in_with_another_machine_once_apple_refuses_the_kept_one() {
    let h = Harness::new();
    h.sign_in(false).expect("sign-in");
    let refused = h.kept_machine();
    h.apple.refuse_known_machines();
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.events("2fa-required").len(), 2);

    // Kept in the place of the other.
    let machine = h.kept_machine();
    assert_ne!(machine, refused);
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.kept_machine(), machine);
    assert_eq!(h.events("2fa-required").len(), 2);
}

#[test]
fn says_when_apple_refuses_every_machine() {
    let h = Harness::new();
    h.apple.refuse_next_machines(u32::MAX);
    let error = h.sign_in(true).expect_err("signed in with a machine Apple refused");
    assert_eq!(error_type(&error), "machine_refused", "{error}");
    let message = error["message"].as_str().unwrap();
    assert!(message.contains("-29004") && message.contains(&format!("each of the {MACHINES}")), "{message}");
    // From every server, no more, and nothing else asked of Apple nor of the
    // player.
    let made = h.machines_made();
    assert!(made.iter().sum::<u32>() == MACHINES && !made.contains(&0), "{made:?}");
    assert_eq!(h.apple.machine_refusals(), MACHINES as usize);
    assert_eq!(h.apple.with_account(EMAIL, |a| a.failed_logins), 0);
    assert!(h.events("2fa-required").is_empty());
    assert_eq!(h.keychain.password(&h.keyring_service, EMAIL), None);
    // No machine Apple refused is kept.
    assert_eq!(h.kept_machine(), None);
}

#[test]
fn keeps_the_machine_there_was_when_apple_takes_no_other() {
    let h = Harness::new();
    h.sign_in(false).expect("sign-in");
    let kept = h.kept_machine();
    h.apple.refuse_known_machines();
    h.apple.refuse_next_machines(u32::MAX);
    let error = h.sign_in(false).expect_err("signed in with a machine Apple refused");
    assert_eq!(error_type(&error), "machine_refused", "{error}");
    assert_eq!(h.apple.machine_refusals(), MACHINES as usize);
    assert_eq!(h.kept_machine(), kept);

    // Should Apple take it again: no new machine, and no code.
    h.apple.state().refused_machines.clear();
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.machines_made().iter().sum::<u32>(), MACHINES);
    assert_eq!(h.events("2fa-required").len(), 1);
}

#[test]
fn keeps_the_machine_apple_took_when_the_password_is_wrong() {
    let h = Harness::new();
    h.apple.refuse_next_machines(1);
    let backwards: String = h.account.password.chars().rev().collect();
    let error = h.sign_in_as(EMAIL, &backwards, false).expect_err("signed in");
    assert_eq!(error_type(&error), "auth", "{error}");
    let machine = h.kept_machine();
    assert!(machine.is_some(), "{}", h.report());
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.kept_machine(), machine);
    assert_eq!(h.apple.machine_refusals(), 1);
}

/// Another machine would have Apple ask the player for another code.
#[test]
fn goes_on_with_no_other_machine_once_a_code_is_asked() {
    let h = Harness::new();
    h.answer_by_hand();
    let signing_in = h.sign_in_later(EMAIL, &h.account.password, false);
    wait_until("the code asked", || h.events("2fa-required").len() == 1);
    h.apple.refuse_known_machines();
    assert!(h.type_code_now(&h.account.code), "the installer was not waiting for the code");
    let error = signing_in.wait().expect_err("signed in with a machine Apple refused");
    assert_eq!(error_type(&error), "machine_refused", "{error}");
    assert_eq!(h.machines_made(), [1, 0, 0, 0]);
    assert_eq!(h.events("2fa-required").len(), 1);
}

#[test]
fn passes_over_the_servers_that_are_down_once_apple_refused_a_machine() {
    let h = Harness::new();
    for down in &h.other_anisettes {
        down.state().down = true;
    }
    h.apple.refuse_next_machines(5);
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.machines_made(), [6, 0, 0, 0]);
}

/// The kept machine as made by the server AT, after Apple refused one of the
/// server Settings names: no other server can use it.
fn made_by(h: &Harness, at: usize) {
    let (chosen, maker) = (h.anisette.url(), h.other_anisettes[at - 1].url());
    h.sign_in_through(&maker, EMAIL, &h.account.password, false).wait().expect("sign-in");
    let mut machine: plist::Dictionary = plist::from_bytes(&h.kept_machine().expect("no machine kept")).unwrap();
    machine.insert("cartouche_server".into(), maker.into());
    machine.insert("cartouche_chosen_server".into(), chosen.into());
    let mut kept = Vec::new();
    plist::to_writer_xml(&mut kept, &machine).unwrap();
    h.keep_machine(&kept);
}

#[test]
fn makes_another_machine_when_the_server_of_the_kept_one_is_down() {
    let h = Harness::new();
    made_by(&h, 1);
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.machines_made(), [0, 1, 0, 0]);
    // Not the server Settings names, which the player could not tell is down.
    h.other_anisettes[0].state().down = true;
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.machines_made(), [0, 1, 1, 0]);
}

/// Apple's server answers that it cannot for now, as long as the program asks
/// for one machine: it may answer for the next one (docs/decisions/249.md).
#[test]
fn makes_another_machine_when_apple_could_not_answer_for_one() {
    let h = Harness::new();
    h.sign_in(false).expect("sign-in");
    h.apple.refuse_known_machines();
    // One server alone, so that it gets each of these answers.
    for down in &h.other_anisettes {
        down.state().down = true;
    }
    for _ in 0..=PAUSES.len() {
        h.apple.fail_next("startMachineProvisioning", Failure::Http(503));
    }
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.apple.failures_left(), [""; 0]);
    assert_eq!(h.machines_made(), [2, 0, 0, 0]);
}

/// What Apple answers to the making of a machine, whichever server signs it,
/// it would answer the next one too (docs/decisions/134.md).
#[test]
fn asks_no_other_server_once_apple_refuses_to_make_a_machine() {
    for step in ["startMachineProvisioning", "finishMachineProvisioning"] {
        let h = Harness::new();
        h.sign_in(false).expect("sign-in");
        h.apple.refuse_known_machines();
        // Those the servers make at the same time.
        for _ in &SERVERS {
            h.apple.fail_next(step, Failure::Http(401));
        }
        let error = h.sign_in(false).expect_err("signed in without a machine");
        assert_eq!(error_type(&error), "anisette", "{step}: {error}");
        assert_eq!(h.machines_made(), [1, 0, 0, 0], "{step}");
        assert_eq!(h.apple.machine_refusals(), 1, "{step}");
    }
}

#[test]
fn asks_the_server_the_player_picks_since() {
    let h = Harness::new();
    made_by(&h, 1);
    let picked = h.other_anisettes[2].url();
    h.sign_in_through(&picked, EMAIL, &h.account.password, false)
        .wait()
        .unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.machines_made(), [0, 1, 0, 1]);
}

#[test]
fn makes_every_machine_at_a_server_of_the_players_own() {
    let h = Harness::new();
    let own = start_anisette();
    h.apple.refuse_next_machines(3);
    h.sign_in_through(&own.url(), EMAIL, &h.account.password, false)
        .wait()
        .unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(own.state().provisionings, 4);
    assert_eq!(h.machines_made(), [0, 0, 0, 0]);
}

/// The keychain as an Installer with isideload 0.5 left it: the anisette
/// machine under the name isideload 0.5 gave it.
fn as_isideload_0_5_left_it(h: &Harness) {
    let machine = h.keychain.remove(&h.keyring_service, ANISETTE_STATE_KEY).expect("an anisette machine");
    h.keychain.set(&h.keyring_service, OLD_ANISETTE_STATE_KEY, &machine);
}

#[test]
fn keeps_the_anisette_machine_an_installer_with_isideload_0_5_made() {
    let mut h = Harness::new();
    h.sign_in(false).expect("sign-in");
    as_isideload_0_5_left_it(&h);

    // The new Installer: the machine Apple trusts since the first code,
    // neither provisioned again nor asked a code for.
    h.restart();
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.anisette.state().provisionings, 1);
    assert_eq!(h.events("2fa-required").len(), 1, "asked again");
    assert_eq!(h.apple.with_account(EMAIL, |a| a.trusted_machines.len()), 1);
    assert!(h.keychain.get(&h.keyring_service, ANISETTE_STATE_KEY).is_some());
    assert_eq!(h.keychain.get(&h.keyring_service, OLD_ANISETTE_STATE_KEY), None);
}

#[test]
fn forgets_on_reset_the_anisette_machine_an_installer_with_isideload_0_5_made() {
    let h = Harness::new();
    h.sign_in(false).expect("sign-in");
    as_isideload_0_5_left_it(&h);
    assert_eq!(h.invoke("reset_anisette_state", json!({})), Ok(json!(true)));
    assert_eq!(h.keychain.get(&h.keyring_service, OLD_ANISETTE_STATE_KEY), None);
    assert_eq!(h.invoke("reset_anisette_state", json!({})), Ok(json!(false)));

    // Not taken over at the next sign-in: a new machine.
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.anisette.state().provisionings, 2);
    assert_eq!(h.events("2fa-required").len(), 2);
}

#[test]
fn keeps_the_password_in_the_keychain_when_asked() {
    let mut h = Harness::new();
    h.sign_in(true).expect("sign-in");
    assert_eq!(h.keychain.password(&h.keyring_service, EMAIL).as_deref(), Some(PASSWORD));
    assert_eq!(h.saved_ids(), [EMAIL]);

    // Never on disk.
    let leaked: Vec<_> = walk(&h.data_dir())
        .into_iter()
        .filter(|p| std::fs::read(p).is_ok_and(|bytes| contains(&bytes, PASSWORD.as_bytes())))
        .collect();
    assert!(leaked.is_empty(), "the password is in {leaked:?}");

    // The next time, the saved account signs in without the password.
    h.restart();
    assert_eq!(h.saved_ids(), [EMAIL]);
    h.invoke("login_stored", json!({ "email": EMAIL, "anisetteServer": h.anisette.url() }))
        .unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.invoke("logged_in_as", json!({})), Ok(json!(EMAIL)));

    // Signing in again does not list it twice.
    h.sign_in(true).expect("sign-in again");
    assert_eq!(h.saved_ids(), [EMAIL]);

    // Removed from the window: from the keychain too. Twice is nothing.
    h.invoke("delete_account", json!({ "email": EMAIL })).expect("delete");
    assert_eq!(h.keychain.password(&h.keyring_service, EMAIL), None);
    assert!(h.saved_ids().is_empty());
    h.invoke("delete_account", json!({ "email": EMAIL })).expect("delete again");
}

#[test]
fn keeps_no_password_unless_asked() {
    let h = Harness::new();
    h.sign_in(false).expect("sign-in");
    assert_eq!(h.keychain.password(&h.keyring_service, EMAIL), None);
    assert!(h.saved_ids().is_empty());
    let error = h
        .invoke("login_stored", json!({ "email": EMAIL, "anisetteServer": h.anisette.url() }))
        .expect_err("signed in with no password kept");
    assert_eq!(error_type(&error), "keyring_with_message", "{error}");
}

#[test]
fn signs_out() {
    let h = Harness::new();
    h.publish_cartouche();
    h.ready();
    h.invoke("invalidate_account", json!({})).expect("sign out");
    assert_eq!(h.invoke("logged_in_as", json!({})), Ok(Value::Null));
    let error = h.install().expect_err("installed signed out");
    assert_eq!(error_type(&error), "not_logged_in");
}

#[test]
fn lists_the_certificates_and_app_ids_of_the_account() {
    let h = Harness::new();
    h.publish_cartouche();
    let other = h.apple.add_foreign_certificate(EMAIL, "SideStore");
    h.ready();
    h.install().unwrap_or_else(|e| panic!("{e}\n{}", h.report()));

    let certificates = h.invoke("get_certificates", json!({})).expect("certificates");
    let machines: Vec<&str> = certificates.as_array().unwrap().iter().filter_map(|c| c["machineName"].as_str()).collect();
    assert_eq!(machines.len(), 2, "{certificates}");
    assert!(machines.contains(&"Cartouche") && machines.contains(&"SideStore"));

    h.invoke("revoke_certificate", json!({ "serialNumber": other })).expect("revoke");
    assert_eq!(h.apple.with_account(EMAIL, |a| a.team.certificates.len()), 1);

    let app_ids = h.invoke("list_app_ids", json!({})).expect("App IDs");
    let identifiers: Vec<&str> = app_ids["appIds"]
        .as_array()
        .unwrap_or_else(|| panic!("{app_ids}"))
        .iter()
        .filter_map(|id| id["identifier"].as_str())
        .collect();
    let ours = format!("{BUNDLE_ID}.{}", h.team_id);
    assert!(identifiers.contains(&ours.as_str()), "{app_ids}");
    let id = app_ids["appIds"]
        .as_array()
        .unwrap()
        .iter()
        .find(|id| id["identifier"] == ours.as_str())
        .unwrap()["appIdId"]
        .as_str()
        .unwrap()
        .to_string();
    h.invoke("delete_app_id", json!({ "appIdId": id })).expect("delete App ID");
    assert!(h.apple.with_account(EMAIL, |a| a.team.app_ids.iter().all(|id| id.identifier != ours)));
}

fn walk(dir: &std::path::Path) -> Vec<std::path::PathBuf> {
    let mut files = Vec::new();
    if let Ok(entries) = std::fs::read_dir(dir) {
        for entry in entries.flatten() {
            let path = entry.path();
            if path.is_dir() {
                files.extend(walk(&path));
            } else {
                files.push(path);
            }
        }
    }
    files
}

fn contains(haystack: &[u8], needle: &[u8]) -> bool {
    haystack.windows(needle.len()).any(|w| w == needle)
}

/// Now and then, Apple's sign-in server says that it cannot answer for now
/// (HTTP 503): each of these answers ended a sign-in, and the player had to
/// start it again (docs/decisions/249.md).
#[test]
fn asks_apple_again_when_its_server_cannot_answer_for_now() {
    let h = Harness::new();
    let steps = ["startMachineProvisioning", "finishMachineProvisioning", "init", "complete", "trusteddevice", "validate"];
    for step in steps {
        h.apple.fail_next(step, Failure::Http(503));
    }
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.apple.failures_left(), [""; 0]);
    // The machine and the code are those of any sign-in.
    assert_eq!(h.machines_made(), [1, 0, 0, 0]);
    assert_eq!(h.events("2fa-required").len(), 1);
}

#[test]
fn says_when_apple_does_not_answer() {
    let h = Harness::new();
    for _ in 0..=PAUSES.len() {
        h.apple.fail_next("init", Failure::Http(503));
    }
    let error = h.sign_in(false).expect_err("signed in without Apple");
    assert!(!error_type(&error).is_empty(), "{error}");
    assert_eq!(h.apple.failures_left(), [""; 0]);
    assert_eq!(h.invoke("logged_in_as", json!({})), Ok(Value::Null));
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
}

#[test]
fn signs_in_once_apple_stops_answering_too_many_requests() {
    // A 429 from Apple: the sign-in fails, and the next one after the wait
    // goes through, on the same anisette machine (resetting it would not
    // help, and costs a new code).
    let h = Harness::new();
    h.sign_in(false).expect("sign-in");
    h.invoke("invalidate_account", json!({})).expect("sign out");
    h.apple.state().too_many_requests = 1;
    h.sign_in(false).expect_err("signed in through a 429");
    h.sign_in(false).unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.anisette.state().provisionings, 1);
    assert_eq!(h.events("2fa-required").len(), 1);
}
