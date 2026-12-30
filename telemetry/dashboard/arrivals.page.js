// The new copies of Cartouche, week by week and by how each was signed:
// how many got a certificate that works, the tunnel of their VPN up, a
// game, a first game played and a second day of play; what they did at the
// steps the app measures on the way to a first game (offer.shown,
// offer.tapped and offer.taken, decisions 231, 239, 241 and 242), and once
// they chose for a game a file that is no IPA (decision 260); and what
// Check my installation found on every copy that opened it (check.done and
// check.fix, decision 243). With the model's helpers (model.page.js):
// arrivals and installChecks, which build (summary.page.js) calls for the
// view's « Arrivées » (view.page.js).
(function (root) {
    "use strict";

    const { DAY, countBy, dayOf, drewFrames, fileChosen, groupBy, median, num, originOf, share, text } = root.CartoucheModel;

    // A copy is new when the first of its reports the window holds is one
    // of the first three it sent (seq): of the 500 copies that started from
    // 3 to 16 December 2026, 499 sent their first in the window and one its
    // second. A copy whose first report of the window came later started
    // before it.
    const STARTED = 3;
    // Under three copies, a week, a way of signing or a step says only that
    // it was too few, never its steps: every figure comes from three copies
    // at least, as everywhere the project counts players.
    const LEAST = 3;
    // How a copy was signed, as the first of its starts that says it
    // (app.opened's signing): with the player's Apple ID, in Cartouche;
    // installed by the player's own SideStore, sidestore.cartouche in
    // 0.16.0, whose build renamed it; with the player's own certificate, by
    // the Cartouche Installer or by a signing app on the iPhone; unsaid by a
    // copy that never got as far as a start that said it.
    const MODES = ["account", "sidestore", "imported", "iphone", "unsaid"];
    const MODE_OF = { account: "account", sidestore: "sidestore", "sidestore.cartouche": "sidestore", imported: "imported", iphone: "iphone" };
    // Those that sign with an Apple ID, through the built-in SideStore,
    // which reaches the iPhone through the tunnel of LocalDevVPN or WireGuard.
    const TUNNELED = new Set(["account", "sidestore"]);
    // How far each copy got. A certificate that works: the Apple ID's
    // sign-in went through, the player's own certificate went in, or a start
    // said LiveContainer's certificate works; a game installed was signed
    // with one, and a game played was installed. The tunnel of the VPN, for
    // a copy that signs with an Apple ID alone: a start said it was up, its
    // tunnel came up after WireGuard's step showed, or Cartouche renewed
    // itself, which it does only with LocalDevVPN connected.
    const STEPS = ["certificate", "tunnel", "installed", "played", "returned"];
    // Where the first game came from, the three ways to have one: Cartouche
    // Cloud, the player's Mac (Cartouche Builder), or an IPA the player had
    // already, from a file on the iPhone or a games folder.
    const PATHS = ["cloud", "mac", "ipa", "unsaid"];
    const PATH_OF = (origin) => (origin === "cloud" ? "cloud" : origin === "mac" ? "mac" : origin ? "ipa" : "unsaid");
    // The steps the app measures on the way to a first game, each with the
    // offers that say it came on screen (shown), its buttons in the order
    // the app shows them (tapped), and the one that says the player did
    // what it asked (taken), with the minutes it took (minutes) or how
    // (kinds); a button of a share sheet says where the sheet sent what it
    // shares (sent): WireGuard's step, with Add Cartouche's tunnel, and the
    // home's banner on a tunnel that never worked (decisions 231 and 239);
    // the guide's step of a Mac, with Send the steps to my Mac, and its step
    // of a games folder (decision 242); Cartouche Cloud's page, then the
    // first game of the account an iPhone linked, counted on the copies
    // linked (after); Ask SideStore and Install again from SideStore; the
    // first step of a copy a signing app signed, the Cartouche Installer
    // first since decision 241; How to get a game, beside Import my copy;
    // and the message of a file chosen for a game that is no IPA (file,
    // decision 260), what each was, How to get a game there, and a game
    // installed since.
    const MEASURED = [
        { key: "wireGuard", shown: ["wireGuardGet"], tapped: ["wireGuardGet", "wireGuardAdd"], sent: ["wireGuardAdd"], taken: "wireGuardGet", minutes: true },
        { key: "tunnelBanner", shown: ["tunnelBanner"], tapped: ["tunnelBanner"], taken: "tunnelBanner", minutes: true },
        { key: "macStep", shown: ["buildCloud"], tapped: ["buildSend", "buildCloud", "buildHaveIPA", "buildSkip"], sent: ["buildSend"] },
        { key: "gamesFolder", shown: ["folderChoose"], tapped: ["folderChoose"], taken: "folderChoose", minutes: true, kinds: true },
        { key: "cloudPage", shown: ["cloudSignUp"], tapped: ["cloudSignUp", "cloudGetCode", "cloudLink"], taken: "cloudSignUp", kinds: true },
        { key: "cloudGame", after: "cloudSignUp", shown: [], tapped: [], taken: "buildCloud", kinds: true },
        {
            key: "signedElsewhere",
            shown: ["importCertificate", "ownCertificateIPA", "signWithProfile"],
            tapped: ["installerFirst", "importCertificate", "ownCertificateIPA", "signWithProfile", "noP12", "getInstaller"],
        },
        { key: "sideStorePairing", shown: [], tapped: ["sideStorePairing"] },
        { key: "sideStoreReinstall", shown: [], tapped: ["sideStoreReinstall"] },
        { key: "howToGetGame", shown: [], tapped: ["howToGetGame"] },
        { key: "fileChosen", file: true, shown: [], tapped: ["howToGetGame"] },
    ];
    // The links of Check my installation, in the page's order, and the
    // reasons that say one is to set right: a problem, which breaks the
    // chain, or a warning, which may (CartoucheInstallCheck.swift). The
    // others say it works, that nothing is to do yet (no games folder, the
    // automation of every night not made, Increased Memory Limit after the
    // setup, the room iOS does not say), or that it was still being read.
    const CHECK_LINKS = ["signature", "appGroup", "liveProcess", "pairing", "appleID", "tunnel", "memory", "gamesFolders", "freeSpace", "updates", "nightly"];
    const CHECK_PROBLEMS = new Set([
        "noCertificate", "certificateRefused", "revoked", "expired", "appGroupLeftOut", "appGroupAnother", "appGroupMissing",
        "liveProcessMissing", "pairingMissing", "notSignedIn", "signInUnfinished", "deviceLeft", "sessionExpired",
        "tunnelNeverWorked", "roomShort",
    ]);
    const CHECK_WARNINGS = new Set([
        "expiresSoon", "memoryReinstall", "memoryMissing", "memoryLeftOut", "memoryNotInProfile", "foldersOffline",
        "foldersUnread", "updateAvailable", "sourceUnread", "nightlyTrouble",
    ]);

    // The Monday of DAY's week, in UTC.
    function weekOf(day) {
        const time = Date.parse(day + "T00:00:00Z");
        return dayOf(time - ((new Date(time).getUTCDay() + 6) % 7) * DAY);
    }

    /** What a copy did since its first report, LIST its reports; null when
     * the window caught it after it started. */
    function arrivalOf(list) {
        const sorted = [...list].sort((a, b) => (a.seq ?? 0) - (b.seq ?? 0));
        const [first] = sorted;
        const seq = num(first.seq);
        if (seq === null || seq > STARTED) return null;
        const named = (name) => sorted.filter((report) => report.kind === "event" && report.name === name);
        const opened = named("app.opened");
        const mode = opened.map((event) => MODE_OF[event.fields.signing]).find(Boolean) ?? "unsaid";
        const offersOf = (events) => new Set(events.map((event) => text(event.fields.offer)).filter(Boolean));
        // How to get a game, tapped in the message of a file chosen that is
        // no IPA, apart from the home's.
        const inMessage = (event) => event.fields.place === "message";
        const buttons = named("offer.tapped");
        const taken = named("offer.taken");
        const takenOf = (offer) => taken.find((event) => event.fields.offer === offer) ?? null;
        const playedDays = new Set(sorted.filter((report) => report.kind === "session" && drewFrames(report)).map((report) => report.day));
        const installs = named("game.installed");
        const files = sorted.filter(fileChosen);
        const played = playedDays.size > 0;
        const installed = played || installs.length > 0;
        const certificate = installed
            || named("account.signedIn").length > 0
            || named("signing.imported").some((event) => event.fields.outcome === "imported")
            || opened.some((event) => event.fields.certificate === "works");
        const vpnSaid = opened.filter((event) => typeof event.fields.vpn === "boolean");
        const tunnelUp = vpnSaid.some((event) => event.fields.vpn === true)
            || takenOf("wireGuardGet") !== null
            || takenOf("tunnelBanner") !== null
            || named("renewal.done").length > 0;
        // Of each offer taken, the minutes it took, as its first said, and
        // every way it was, as each said: an offer of a share sheet, or the
        // first game of Cartouche Cloud, says each of its kinds once.
        const minutes = {};
        const kinds = {};
        for (const event of taken) {
            const offer = text(event.fields.offer);
            if (!offer) continue;
            if (!(offer in minutes) && num(event.fields.minutes) !== null) minutes[offer] = num(event.fields.minutes);
            const kind = text(event.fields.kind);
            if (kind) (kinds[offer] ??= new Set()).add(kind);
        }
        return {
            install: first.install,
            week: weekOf(first.day),
            device: first.device,
            version: first.cartouche,
            mode,
            certificate,
            tunnel: TUNNELED.has(mode) ? (tunnelUp ? true : vpnSaid.length ? false : null) : null,
            installed,
            played,
            returned: playedDays.size > 1,
            path: installed ? PATH_OF(installs.length ? originOf(installs[0]) : null) : null,
            shown: offersOf(named("offer.shown")),
            tapped: offersOf(buttons.filter((event) => !inMessage(event))),
            taken: offersOf(taken),
            minutes,
            kinds,
            // What the files chosen were, no IPA, the buttons tapped in their
            // message, and whether a game was installed after the first.
            files: new Set(files.map((event) => text(event.fields.kind)).filter(Boolean)),
            tappedInMessage: offersOf(buttons.filter(inMessage)),
            installedSince: files.length > 0 && installs.some((event) => (event.seq ?? 0) > (files[0].seq ?? 0)),
        };
    }

    // How far COPIES got: their number, and each step's share of those that
    // say it, unless they are too few.
    function tally(copies) {
        if (copies.length < LEAST) return { copies: copies.length, few: true, steps: null };
        return { copies: copies.length, few: false, steps: Object.fromEntries(STEPS.map((key) => [key, share(copies, (copy) => copy[key])])) };
    }
    const byMode = (copies) => Object.fromEntries(MODES.map((mode) => [mode, tally(copies.filter((copy) => copy.mode === mode))]));

    /** The new copies of the window: by week, the newest first, then over
     * the whole of it, each by how it was signed; where their first game
     * came from; and what they did at each step the app measures. REPORTS:
     * the iPhones' reports, each session once; DATA: what /data answered;
     * FILTERS: the device and the version a copy started on. */
    function arrivals(reports, data, filters = {}) {
        const copies = [];
        for (const list of groupBy(reports, (report) => report.install).values()) {
            const copy = arrivalOf(list);
            if (!copy) continue;
            if (filters.device && copy.device !== filters.device) continue;
            if (filters.version && copy.version !== filters.version) continue;
            copies.push(copy);
        }
        const weeks = [...groupBy(copies, (copy) => copy.week)]
            .sort(([a], [b]) => (a < b ? 1 : a > b ? -1 : 0))
            .map(([week, list]) => {
                const end = dayOf(Date.parse(week + "T00:00:00Z") + 6 * DAY);
                return {
                    week,
                    end,
                    // The window starts within it: the copies of its days before are not there.
                    cut: !!data.from && week < data.from,
                    // Not over yet: its copies, and the steps of the latest weeks, are still coming.
                    running: !!data.today && end >= data.today,
                    all: tally(list),
                    modes: byMode(list),
                };
            });
        const installed = copies.filter((copy) => copy.path);
        const paths = PATHS.map((path) => ({ key: path, copies: installed.filter((copy) => copy.path === path).length }));
        // The copies of LIST by each of the names OF gives them, the most
        // first; by each way they took OFFER.
        const copiesBy = (list, of) => countBy(list.flatMap((copy) => [...of(copy)].map((name) => ({ name }))), (item) => item.name)
            .map((row) => ({ key: row.key, copies: row.count }));
        const kindsOf = (list, offer) => copiesBy(list, (copy) => copy.kinds[offer] ?? []);
        const measured = MEASURED.map((step) => {
            // Those it came on screen to; for the first game of Cartouche
            // Cloud, the copies linked to it, which it comes to; for the
            // message of a file, those that chose one.
            const seen = step.file ? copies.filter((copy) => copy.files.size)
                : step.after ? copies.filter((copy) => copy.taken.has(step.after) || copy.taken.has(step.taken))
                : step.shown.length ? copies.filter((copy) => step.shown.some((offer) => copy.shown.has(offer))) : null;
            const tapped = step.tapped.map((offer) => {
                const button = { offer, copies: copies.filter((copy) => (step.file ? copy.tappedInMessage : copy.tapped).has(offer)).length };
                if (step.sent?.includes(offer)) button.sent = kindsOf(copies, offer);
                return button;
            });
            const base = seen ? seen.length : copies.filter((copy) => step.tapped.some((offer) => copy.tapped.has(offer))).length;
            const took = step.file ? seen.filter((copy) => copy.installedSince)
                : step.taken ? copies.filter((copy) => copy.taken.has(step.taken)) : null;
            return {
                key: step.key,
                // How many copies it came on screen to, for a step that says so.
                shown: seen ? seen.length : null,
                // What the files chosen were, for their message.
                files: step.file ? copiesBy(seen, (copy) => copy.files) : null,
                tapped,
                // The offer whose offer.taken says it was done, and how many copies did.
                offer: step.taken ?? null,
                taken: took ? took.length : null,
                // The minutes from the step to what it asked, and how it was done.
                minutes: step.minutes ? median(took.map((copy) => copy.minutes[step.taken])) : null,
                kinds: step.kinds ? kindsOf(took, step.taken) : null,
                // Seen or tapped by too few to say more.
                few: base > 0 && base < LEAST,
            };
        });
        return {
            copies: copies.length,
            weeks,
            period: { all: tally(copies), modes: byMode(copies) },
            paths,
            installed: installed.length,
            measured,
        };
    }

    /** What Check my installation found on the copies that opened it,
     * new or not, each once: DONE, its check.done events of the filters
     * picked, each a check the page read to its end; FIXES, its check.fix
     * events, each a button tapped under a link. How many copies opened it,
     * how many of them its first check found a problem on, and of those
     * that checked again, how many the last found none on; each link's
     * reasons to set it right, on the first check and on the last; and the
     * buttons the copies tapped. */
    function installChecks(done, fixes) {
        const bySeq = (a, b) => (a.seq ?? 0) - (b.seq ?? 0);
        const wrong = (check) => CHECK_LINKS.map((link) => ({ link, reason: text(check.fields[link]) }))
            .filter((said) => CHECK_PROBLEMS.has(said.reason) || CHECK_WARNINGS.has(said.reason));
        const problems = (check) => num(check.fields.problems) ?? 0;
        const copies = [...groupBy(done, (event) => event.install).values()].map((list) => {
            const sorted = [...list].sort(bySeq);
            return { first: sorted[0], last: sorted.at(-1), checks: sorted.length };
        });
        const troubled = copies.filter((copy) => problems(copy.first) > 0);
        const again = troubled.filter((copy) => copy.checks > 1);
        const reasons = new Map();
        const tell = (check, when) => {
            for (const said of wrong(check)) {
                const key = said.link + "|" + said.reason;
                if (!reasons.has(key)) reasons.set(key, { link: said.link, reason: said.reason, problem: CHECK_PROBLEMS.has(said.reason), first: 0, last: 0 });
                reasons.get(key)[when] += 1;
            }
        };
        for (const copy of copies) {
            tell(copy.first, "first");
            tell(copy.last, "last");
        }
        return {
            copies: copies.length,
            few: copies.length < LEAST,
            // Its first check found a link that breaks the chain.
            troubled: troubled.length,
            // Of those, the copies that checked again, and those whose last check found none.
            again: again.length,
            mended: again.filter((copy) => problems(copy.last) === 0).length,
            // Each reason to set a link right, a problem or a warning, the
            // copies that had it at their first check, and at their last.
            reasons: [...reasons.values()].sort((a, b) => b.first - a.first || b.last - a.last || CHECK_LINKS.indexOf(a.link) - CHECK_LINKS.indexOf(b.link)),
            // The buttons tapped under a link, each copy once.
            fixes: countBy(fixes.filter((event) => text(event.fields.fix)), (event) => event.fields.fix).map((row) => ({ key: row.key, copies: row.installs })),
        };
    }

    // What build, the view and the tests read.
    Object.assign(root.CartoucheModel, { ARRIVAL_STEPS: STEPS, ARRIVAL_MODES: MODES, ARRIVAL_PATHS: PATHS, CHECK_LINKS, LEAST, STARTED, arrivals, installChecks, weekOf });
})(typeof window !== "undefined" ? window : globalThis);
