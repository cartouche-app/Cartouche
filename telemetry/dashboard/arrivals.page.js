// The new copies of Cartouche, week by week and by how each was signed:
// how many got a certificate that works, the tunnel of their VPN up, a
// game, a first game played and a second day of play; and what they did at
// the steps the app measures on the way to a first game (offer.shown,
// offer.tapped and offer.taken, decision 231). With the model's helpers
// (model.page.js): arrivals, which build (summary.page.js) calls for the
// view's « Arrivées » (view.page.js).
(function (root) {
    "use strict";

    const { DAY, countBy, dayOf, drewFrames, groupBy, median, num, originOf, share, text } = root.CartoucheModel;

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
    // offers that say it came on screen (shown), its buttons (tapped), and
    // the one that says the player did what it asked (taken): WireGuard's
    // step (A4), the guide's step of a Mac and Cartouche Cloud's page (A1),
    // Ask SideStore and Install again from SideStore (A2), the first step of
    // a copy a signing app signed (A3), and How to get a game.
    const MEASURED = [
        { key: "wireGuard", shown: ["wireGuardGet"], tapped: ["wireGuardGet"], taken: "wireGuardGet" },
        { key: "macStep", shown: ["buildCloud"], tapped: ["buildCloud", "buildHaveIPA", "buildSkip"] },
        { key: "cloudPage", shown: ["cloudSignUp"], tapped: ["cloudSignUp", "cloudGetCode", "cloudLink"], taken: "cloudSignUp" },
        { key: "signedElsewhere", shown: ["importCertificate", "ownCertificateIPA"], tapped: ["importCertificate", "ownCertificateIPA", "noP12", "getInstaller"] },
        { key: "sideStorePairing", shown: [], tapped: ["sideStorePairing"] },
        { key: "sideStoreReinstall", shown: [], tapped: ["sideStoreReinstall"] },
        { key: "howToGetGame", shown: [], tapped: ["howToGetGame"] },
    ];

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
        const offers = (name) => new Set(named(name).map((event) => text(event.fields.offer)).filter(Boolean));
        const taken = named("offer.taken");
        const takenOf = (offer) => taken.find((event) => event.fields.offer === offer) ?? null;
        const playedDays = new Set(sorted.filter((report) => report.kind === "session" && drewFrames(report)).map((report) => report.day));
        const installs = named("game.installed");
        const played = playedDays.size > 0;
        const installed = played || installs.length > 0;
        const certificate = installed
            || named("account.signedIn").length > 0
            || named("signing.imported").some((event) => event.fields.outcome === "imported")
            || opened.some((event) => event.fields.certificate === "works");
        const vpnSaid = opened.filter((event) => typeof event.fields.vpn === "boolean");
        const tunnelUp = vpnSaid.some((event) => event.fields.vpn === true) || takenOf("wireGuardGet") !== null || named("renewal.done").length > 0;
        const wireGuard = takenOf("wireGuardGet");
        const cloud = takenOf("cloudSignUp");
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
            shown: offers("offer.shown"),
            tapped: offers("offer.tapped"),
            taken: new Set(taken.map((event) => text(event.fields.offer)).filter(Boolean)),
            wireGuardMinutes: wireGuard ? num(wireGuard.fields.minutes) : null,
            cloudKind: cloud ? text(cloud.fields.kind) : null,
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
        const measured = MEASURED.map((step) => {
            const shown = copies.filter((copy) => step.shown.some((offer) => copy.shown.has(offer)));
            const tapped = step.tapped.map((offer) => ({ offer, copies: copies.filter((copy) => copy.tapped.has(offer)).length }));
            const base = step.shown.length ? shown.length : copies.filter((copy) => step.tapped.some((offer) => copy.tapped.has(offer))).length;
            const took = step.taken ? copies.filter((copy) => copy.taken.has(step.taken)) : null;
            return {
                key: step.key,
                // How many copies it came on screen to, for a step that says so.
                shown: step.shown.length ? shown.length : null,
                tapped,
                taken: took ? took.length : null,
                // The minutes from WireGuard's step to its tunnel, and how a copy linked to Cartouche Cloud.
                minutes: step.key === "wireGuard" ? median(took.map((copy) => copy.wireGuardMinutes)) : null,
                kinds: step.key === "cloudPage" ? countBy(took.filter((copy) => copy.cloudKind), (copy) => copy.cloudKind).map((row) => ({ key: row.key, copies: row.count })) : null,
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

    // What build, the view and the tests read.
    Object.assign(root.CartoucheModel, { ARRIVAL_STEPS: STEPS, ARRIVAL_MODES: MODES, ARRIVAL_PATHS: PATHS, LEAST, STARTED, arrivals, weekOf });
})(typeof window !== "undefined" ? window : globalThis);
