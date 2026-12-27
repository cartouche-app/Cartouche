//! Signing in once on the Mac, then never again with the password while
//! Apple keeps the session (the player, 26 November: "sans garder le mot de
//! passe, mais faut pas que ca lui demande son mot de passe a chaque fois").

use std::time::Duration;

use cartouche_signer::{Kind, session};
use isideload::{anisette::remote_v3::ANISETTE_STATE_KEY, util::storage::InMemoryStorage};

use crate::harness::*;

#[tokio::test(flavor = "multi_thread")]
async fn signs_in_with_a_code_and_keeps_no_password() {
    let h = Harness::new().await;
    let info = h.sign_in().await;
    assert!(info.signed_in);
    assert_eq!(info.email.as_deref(), Some(EMAIL));
    assert_eq!(info.team_id.as_deref(), Some(h.team_id.as_str()));

    let files = h.signer_files();
    assert!(files.iter().any(|(p, _)| p.ends_with("session.json")), "no session.json: {files:?}");
    for (path, data) in &files {
        let text = String::from_utf8_lossy(data);
        assert!(!text.contains(PASSWORD), "{} holds the password", path.display());
    }
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        let mode = |p: &std::path::Path| std::fs::metadata(p).unwrap().permissions().mode() & 0o777;
        assert_eq!(mode(&h.env.session_file()), 0o600);
        assert_eq!(mode(&h.env.folder), 0o700);
        assert_eq!(mode(&h.env.isideload_folder()), 0o700);
    }
}

#[tokio::test(flavor = "multi_thread")]
async fn a_wrong_password_is_said_so_and_keeps_nothing() {
    let h = Harness::new().await;
    let error = session::sign_in(&h.env, EMAIL, "Wrong-Horse-8", h.codes()).await.unwrap_err();
    assert_eq!(error.kind, Kind::WrongPassword, "{error}");
    assert!(!h.env.session_file().exists());
    assert!(!session::info(&h.env).unwrap().signed_in);
}

/// Apple refuses many new anisette machines since 22 December 2026, before
/// the password (docs/decisions/245.md): the Mac said the password was
/// wrong, and signed in with the same machine each time.
#[tokio::test(flavor = "multi_thread")]
async fn signs_in_with_another_machine_when_apple_refuses_one() {
    let h = Harness::new().await;
    h.apple.refuse_next_machines(20);
    let info = h.sign_in().await;
    assert!(info.signed_in);
    let refused = info.refused_machines.expect("no machine refused");
    assert!((17..=20).contains(&refused), "{refused} refused\n{}", h.report());

    // What follows goes on with the machine Apple took, from the server that
    // made it, which alone knows it.
    let machine = h.kept_machine().expect("no machine kept");
    session::resume(&h.env).await.unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.kept_machine().as_ref(), Some(&machine));
    // As does the next sign-in, which Apple refuses nothing.
    assert_eq!(h.sign_in().await.refused_machines, None);
    assert_eq!(h.kept_machine(), Some(machine));
}

/// Without the app's name, Apple refuses a sign-in since 25 December 2026 as
/// if the account were unknown (docs/decisions/248.md).
#[tokio::test(flavor = "multi_thread")]
async fn names_the_app_to_apple_in_a_sign_in_and_what_follows() {
    let h = Harness::new().await;
    h.sign_in().await;
    h.apple.end_xcode_tokens(EMAIL);
    session::resume(&h.env).await.unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.apple.state().nameless, [""; 0]);
}

/// Now and then, Apple's sign-in server says that it cannot answer for now
/// (HTTP 503): each of these answers ended a sign-in, or the renewal that
/// asked for a new token (docs/decisions/249.md).
#[tokio::test(flavor = "multi_thread")]
async fn asks_apple_again_when_its_server_cannot_answer_for_now() {
    let h = Harness::new().await;
    let steps = [
        "startMachineProvisioning",
        "finishMachineProvisioning",
        "init",
        "complete",
        "trusteddevice",
        "validate",
        "apptokens",
    ];
    for step in steps {
        h.apple.fail_next(step, AppleFailure::Http(503));
    }
    h.sign_in().await;
    assert_eq!(h.apple.failures_left(), [""; 0]);
    // The machine is that of any sign-in.
    assert_eq!(h.machines_made(), [1, 0, 0, 0]);

    h.apple.end_xcode_tokens(EMAIL);
    h.apple.fail_next("apptokens", AppleFailure::Http(503));
    session::resume(&h.env).await.unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.apple.failures_left(), [""; 0]);
}

/// Its developer services do more than answer: they add a device, or make a
/// certificate. What they could not answer is not asked again.
#[tokio::test(flavor = "multi_thread")]
async fn asks_the_developer_services_once() {
    let h = Harness::new().await;
    for _ in 0..2 {
        h.apple.fail_next("listTeams", AppleFailure::Http(503));
    }
    let error = session::sign_in(&h.env, EMAIL, &h.account.password, h.codes()).await.unwrap_err();
    assert_eq!(h.apple.failures_left(), ["listTeams"], "{error}");
}

#[tokio::test(flavor = "multi_thread")]
async fn apple_refusing_every_machine_is_no_wrong_password() {
    let h = Harness::new().await;
    h.apple.refuse_next_machines(u32::MAX);
    let error = session::sign_in(&h.env, EMAIL, &h.account.password, h.codes()).await.unwrap_err();
    assert_eq!(error.kind, Kind::MachineRefused, "{error}");
    assert_eq!(error.code, Some(-29004), "{error}");
    assert_eq!(error.refused_machines, Some(MACHINES));
    assert_eq!(h.machines_made().iter().sum::<u32>(), MACHINES);
    assert_eq!(h.kept_machine(), None);
    assert!(!h.env.session_file().exists());
}

#[tokio::test(flavor = "multi_thread")]
async fn a_sign_in_apple_refuses_leaves_the_session_its_machine() {
    let h = Harness::new().await;
    h.sign_in().await;
    h.apple.refuse_known_machines();
    h.apple.refuse_next_machines(u32::MAX);
    let machine = h.kept_machine();
    let error = session::sign_in(&h.env, EMAIL, &h.account.password, h.codes()).await.unwrap_err();
    assert_eq!(error.kind, Kind::MachineRefused, "{error}");
    let made = h.machines_made();
    session::resume(&h.env).await.unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!((h.kept_machine(), h.machines_made()), (machine, made), "a new machine");
}

#[tokio::test(flavor = "multi_thread")]
async fn only_apples_word_on_the_password_makes_it_a_wrong_one() {
    let h = Harness::new().await;
    for (code, message, kind) in [
        (-20970, "Your account information was entered incorrectly.", Kind::WrongPassword),
        (-22421, "This action could not be completed. Try again.", Kind::Apple),
        (-22405, "This Action Cannot Be Completed", Kind::Apple),
        (-22411, "Too many attempts. Try again later.", Kind::TooManyRequests),
    ] {
        h.apple.fail_next("init", AppleFailure::Auth(code, message.into()));
        let error = session::sign_in(&h.env, EMAIL, &h.account.password, h.codes()).await.unwrap_err();
        assert_eq!((error.kind, error.code), (kind, Some(code)), "{error}");
        assert_eq!(error.refused_machines, None);
    }
    // None of them is the machine's: the same serves for each.
    h.sign_in().await;
    assert_eq!(h.machines_made(), [1, 0, 0, 0]);
}

/// The servers of a sign-in that started, the first of them alone answering,
/// with how long it waits for the others.
fn with_silent_servers(h: &Harness) -> Machines {
    for silent in &h.other_anisettes {
        silent.state().silent = true;
    }
    let storage = Box::new(InMemoryStorage::new());
    let mut machines = Machines::new(&h.env.anisette_url, &h.env.anisette_servers, storage);
    machines.server_wait = Duration::from_secs(1);
    machines
}

/// One that takes the request and never answers would hold the sign-in for
/// ever.
#[tokio::test(flavor = "multi_thread")]
async fn passes_over_servers_that_never_answer() {
    let h = Harness::new().await;
    h.apple.refuse_next_machines(3);
    let mut machines = with_silent_servers(&h);
    let signed_in = machines.sign_in(EMAIL, &h.account.password, h.env.apple_proxy.clone(), h.codes()).await;
    signed_in.unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.machines_made(), [4, 0, 0, 0]);
    assert_eq!(machines.refused, 3);
}

#[tokio::test(flavor = "multi_thread")]
async fn ends_though_servers_never_answer() {
    let h = Harness::new().await;
    h.apple.refuse_next_machines(u32::MAX);
    let mut machines = with_silent_servers(&h);
    let signed_in = machines.sign_in(EMAIL, &h.account.password, h.env.apple_proxy.clone(), h.codes()).await;
    assert!(signed_in.is_err(), "signed in with a machine Apple refused");
    assert_eq!(h.machines_made(), [MACHINES, 0, 0, 0]);
    assert_eq!(machines.refused, MACHINES);
}

#[tokio::test(flavor = "multi_thread")]
async fn no_code_closes_the_sign_in() {
    let h = Harness::new().await;
    let cancel: session::CodeAsker = std::sync::Arc::new(|_| {
        use futures::FutureExt;
        async { Ok(isideload::auth::apple_account::TwoFactorCallbackResponse::Abort) }.boxed()
    });
    let error = session::sign_in(&h.env, EMAIL, PASSWORD, cancel).await.unwrap_err();
    assert_eq!(error.kind, Kind::Cancelled, "{error}");
    assert!(!h.env.session_file().exists());
}

#[tokio::test(flavor = "multi_thread")]
async fn the_session_comes_back_without_the_password() {
    let h = Harness::new().await;
    h.sign_in().await;
    let sign_ins = h.sign_ins();
    let resumed = session::resume(&h.env).await.unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(resumed.team.team_id, h.team_id);
    assert!(!resumed.refreshed);
    assert_eq!(h.sign_ins(), sign_ins, "signed in again");
}

#[tokio::test(flavor = "multi_thread")]
async fn a_new_xcode_token_comes_from_the_session_without_the_password() {
    let h = Harness::new().await;
    h.sign_in().await;
    let before = session::load(&h.env).unwrap().unwrap();
    let sign_ins = h.sign_ins();
    h.apple.end_xcode_tokens(EMAIL);

    let resumed = session::resume(&h.env).await.unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert!(resumed.refreshed);
    assert_eq!(h.sign_ins(), sign_ins, "signed in again");
    let after = session::load(&h.env).unwrap().unwrap();
    assert_ne!(after.xcode.token, before.xcode.token, "the new token is not kept");
    assert!(after.refreshed.is_some());
    // And the next time, that one serves.
    assert!(!session::resume(&h.env).await.unwrap().refreshed);
}

#[tokio::test(flavor = "multi_thread")]
async fn once_apple_ends_the_session_only_the_password_signs_in_again() {
    let h = Harness::new().await;
    h.sign_in().await;
    h.apple.end_session(EMAIL);
    let error = session::resume(&h.env).await.err().expect("resumed an ended session");
    assert_eq!(error.kind, Kind::SessionEnded, "{error}");
    // The session stays until the player signs in again: the app says
    // what to do, the signer forgets nothing on its own.
    assert!(session::info(&h.env).unwrap().signed_in);
    h.sign_in().await;
    session::resume(&h.env).await.unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
}

#[tokio::test(flavor = "multi_thread")]
async fn signing_out_forgets_the_session() {
    let h = Harness::new().await;
    h.sign_in().await;
    session::sign_out(&h.env).unwrap();
    assert!(!session::info(&h.env).unwrap().signed_in);
    let error = session::resume(&h.env).await.err().expect("resumed without a session");
    assert_eq!(error.kind, Kind::NoSession);
    // Twice is no error.
    session::sign_out(&h.env).unwrap();
}

#[tokio::test(flavor = "multi_thread")]
async fn keeps_the_anisette_machine_a_signer_with_isideload_0_5_made() {
    let h = Harness::new().await;
    h.sign_in().await;
    // As a signer with isideload 0.5 left its folder: the machine under the
    // name isideload 0.5 gave it.
    let folder = h.env.isideload_folder();
    std::fs::rename(folder.join(ANISETTE_STATE_KEY), folder.join("anisette_state")).expect("an anisette machine");

    // The machine the session was made with, not a new one.
    session::resume(&h.env).await.unwrap_or_else(|e| panic!("{e}\n{}", h.report()));
    assert_eq!(h.anisette.state().provisionings, 1, "a new machine");
    assert!(folder.join(ANISETTE_STATE_KEY).is_file());
    assert!(!folder.join("anisette_state").exists());
}
