// What the page shows, summed up from the reports /data sends (dashboard/
// worker.js): pure functions, no page, so that the tests can run them.
// This script holds the model's names and helpers; build, what the page
// shows (summary.page.js), and the sample data (sample.page.js) sum up
// with them, and the view (view.page.js) reads them.
(function (root) {
    "use strict";

    const DAY = 86400000;
    // How a session ended (CartoucheGameLog.swift): no end is a session that
    // showed no sign of trouble, and so is a game the player quit behind the
    // console; "unknown" a game closed by the player as much as one iOS
    // stopped without a word.
    const ENDS = ["ok", "unknown", "boot", "memory", "crash"];
    const END_OF = { crash: "crash", "memory-likely": "memory", "boot-failed": "boot", quit: "ok", unknown: "unknown" };
    const BAD = new Set(["crash", "memory", "boot"]);
    const THERMAL = ["nominal", "fair", "serious", "critical"];

    // A session's slowest 5% counts only from the second reading of its log
    // (reader 2), as on the game sheets (telemetry/sheets.py, SLOWEST_READER):
    // nxnative times each stretch of 300 frames by the clock, and the first
    // reading counted a stretch that held a pause, the game left behind the
    // console or Cartouche in the background, at the rate that pause brought
    // it to, such as 4 fps for a median of 59.6.
    const SLOWEST_READER = 2;
    // The Duo's fold counts only from the third reading (reader 3): before
    // it, display.foldSplit was true for any iPhone upright, which nxnative
    // splits at the middle of its screen too.
    const FOLD_READER = 3;
    // A game nxnative stopped when the system took the GPU away from it
    // (end.cause gpuLost) says so only from the fourth reading (reader 4):
    // before it, that was a crash like any other abort, or an end the log of
    // a Mac did not tell.
    const GPU_LOST_READER = 4;
    // The pictures a game saved to its album count only from the eighth
    // reading (reader 8): before it, a session said none, whatever the game
    // saved.
    const ALBUM_READER = 8;
    // A crash in the game's own code says where it happened, as nxnative's log
    // names the game's modules and the offset in them (main+0x8903c8): the same
    // address on several iPhones is the same bug. An abort stops in the
    // system's pthread_kill, at the same address whatever the game aborted for:
    // those are told apart by their game, not by their address.
    const GAME_CODE = /^(?:main|sdk|subsdk\d*|rtld)\+0x[0-9a-f]+$/i;
    // A game's share of time hot counts from half an hour measured: a session
    // of a few minutes on a hot day says nothing of the game.
    const HOT_MINUTES = 30;
    // An error the newest version did not send is gone from it only once
    // enough copies run that version to tell.
    const GONE_COPIES = 10;
    // A game no session drew a frame of, though its sessions lasted this long
    // in all, may run while its log counts no frame.
    const UNCOUNTED_MINUTES = 30;

    // A game's status, by the game sheets' rules (telemetry/sheets.py), each
    // iPhone counting once by the median of its own sessions: "none" when no
    // session drew a frame; "boots" when half of them or more ended badly;
    // "issues" when a tenth of them did, or the frame rate is under 90 % of
    // the rate the game asks for, or that of its slowest 5 % under 75 %;
    // "playable" otherwise.
    const STATUSES = ["playable", "issues", "boots", "none"];
    const STATUS_RULES = { boots: 0.5, issues: 0.1, fps: 0.9, slowest: 0.75 };

    // What "À regarder" lists: how many points at most, and from how many
    // copies, iPhones, Macs or failures each kind is worth a look.
    const ATTENTION = { items: 8, signInCopies: 3, gameIphones: 2, buildMacs: 2, newErrorCopies: 2, crashIphones: 2, memoryShare: 0.95, renewalCopies: 3, cloudBuilds: 2 };

    // Every field of a session the page shows, so that a field the server
    // starts to send is not left out (telemetry/test/model.test.js).
    const SHOWN = [
        "session", "gameVersion", "nxnative", "nxnativeChanged", "chain", "bcTextures", "settings", "minutes", "reader", "frames",
        "targetFps",
        "fps.median", "fps.low5", "frameMs.p50", "frameMs.p95", "frameMs.p99", "gpuMs.p50", "gpuMs.p95", "gpuMs.p99",
        "overTargetPercent", "droppedPercent", "stutters.count", "stutters.perMinute", "stutters.shaders", "stutters.textures",
        "stutters.other", "shaderStallMsPerMinute", "prepare.seconds", "prepare.lines", "pipelineArchive", "prebuild.seconds",
        "prebuild.built", "prebuild.archived", "prewarmLists.downloaded", "prewarmLists.skipped", "missingShaders", "cpu.watts", "cpu.percent", "cpu.performanceCoresPercent", "gpuBusyMsPerSecond", "thermal.nominal", "thermal.fair", "thermal.serious",
        "thermal.critical", "thermal.seriousAfterMinutes", "lowPowerMinutes", "memory.peakMiB", "memory.exactPeak",
        "memory.gpuPeakMiB", "memory.lowestHeadroomMiB", "guestFile", "upscaler.kind", "upscaler.gpuMs", "frameGeneration.state", "frameGeneration.shown", "frameGeneration.skipped", "frameGeneration.paused", "frameGeneration.gpuMs",
        "audioUnderrunsPerMinute", "display.tv", "display.foldSplit", "dlc", "otherAudio", "stretched", "mods", "cheats", "mii.heads", "mii.miis", "album.saved", "album.failed", "end.kind", "end.signal",
        "end.pc", "end.lr", "end.cause", "end.exitCode", "end.told", "process.limitMiB", "process.peakMiB", "process.lastAvailableMiB", "process.quit",
        "process.screens",
    ];

    const num = (value) => (typeof value === "number" && Number.isFinite(value) ? value : null);
    const flag = (value) => (value === true || value === 1 ? true : value === false || value === 0 ? false : null);
    const text = (value) => (typeof value === "string" && value !== "" ? value : null);

    function median(values) {
        const sorted = values.map(num).filter((value) => value !== null).sort((a, b) => a - b);
        if (!sorted.length) return null;
        const middle = sorted.length >> 1;
        return sorted.length % 2 ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2;
    }
    function sum(values) {
        let total = 0;
        for (const value of values) if (num(value) !== null) total += value;
        return total;
    }
    function highest(values) {
        let found = null;
        for (const value of values) if (num(value) !== null && (found === null || value > found)) found = value;
        return found;
    }
    // The share of ITEMS for which TEST is true, among those it knows.
    function share(items, read) {
        let known = 0;
        let yes = 0;
        for (const item of items) {
            const value = flag(read(item));
            if (value === null) continue;
            known += 1;
            if (value) yes += 1;
        }
        return known ? { share: yes / known, yes, known } : null;
    }
    // Under FEW copies, a share reads as a trend it is not: one copy of 48
    // moves it 2 points, one of 12 more than 8. The page then gives its
    // counts alone (README.md#reading-the-numbers).
    const FEW = 20;
    const WHOLE = new Intl.NumberFormat("fr-FR", { maximumFractionDigits: 0 });
    // A share as the page writes it, FOUND as share() gives it: its percent
    // and what it counts, or its counts alone under FEW.
    function shareWords(found, digits = 0) {
        if (!found) return null;
        const counts = WHOLE.format(found.yes) + " sur " + WHOLE.format(found.known);
        if (found.known < FEW) return counts;
        return new Intl.NumberFormat("fr-FR", { style: "percent", maximumFractionDigits: digits }).format(found.share) + " (" + counts + ")";
    }
    function groupBy(items, key) {
        const groups = new Map();
        for (const item of items) {
            const name = key(item);
            if (name === null || name === undefined) continue;
            if (!groups.has(name)) groups.set(name, []);
            groups.get(name).push(item);
        }
        return groups;
    }
    // [{ key, count, installs }], the most first.
    function countBy(items, key) {
        return [...groupBy(items, key)]
            .map(([name, list]) => ({ key: name, count: list.length, installs: new Set(list.map((item) => item.install)).size }))
            .sort((a, b) => b.count - a.count || String(a.key).localeCompare(String(b.key)));
    }
    function mode(values) {
        const counted = countBy(values.filter((value) => value !== null && value !== undefined).map((value) => ({ value })), (item) => item.value);
        return counted.length ? counted[0].key : null;
    }
    // The latest of each group, by seq: what a copy of Cartouche last said.
    function latestBy(items, key) {
        const kept = new Map();
        for (const item of items) {
            const name = key(item);
            const known = kept.get(name);
            if (!known || (item.seq ?? 0) > (known.seq ?? 0)) kept.set(name, item);
        }
        return [...kept.values()];
    }
    // The versions of Cartouche it published for the iPhone, as their notes
    // in app/releases name them, which the deploy lists in the page's
    // catalog (deploy.sh): a copy built without Cartouche's packaging says
    // LiveContainer's own version, and one built or signed elsewhere may
    // say a version Cartouche never published. Neither is the newest, nor
    // an update. Without the list, every version counts as published.
    function publishedIn(catalog) {
        const list = Array.isArray(catalog?.versions) && catalog.versions.length ? new Set(catalog.versions) : null;
        return (version) => typeof version === "string" && version !== "" && (!list || list.has(version));
    }
    // Versions such as 0.10.0, the newest first.
    function newestFirst(a, b) {
        const left = String(a).split(/[.-]/);
        const right = String(b).split(/[.-]/);
        for (let index = 0; index < Math.max(left.length, right.length); index += 1) {
            const x = Number(left[index] ?? 0);
            const y = Number(right[index] ?? 0);
            if (Number.isNaN(x) || Number.isNaN(y)) return String(b).localeCompare(String(a));
            if (x !== y) return y - x;
        }
        return 0;
    }
    function histogram(values, edges) {
        // EDGES: [{ label, from, to, tone }]: from included, to excluded.
        return edges.map((edge) => ({
            ...edge,
            count: values.filter((value) => value !== null && value >= edge.from && value < edge.to).length,
        }));
    }

    const dayOf = (time) => new Date(time).toISOString().slice(0, 10);
    function dayList(from, to) {
        const days = [];
        for (let time = Date.parse(from + "T00:00:00Z"); time <= Date.parse(to + "T00:00:00Z") && days.length < 800; time += DAY) {
            days.push(dayOf(time));
        }
        return days;
    }

    /** The reports of /data as objects: a session's fields under their
     * paths, such as "fps.median"; an event's under fields. */
    function expand(data) {
        const report = data?.columns?.report ?? [];
        const session = data?.columns?.session ?? [];
        const at = {};
        report.forEach((name, index) => (at[name] = index));
        const sessions = [];
        const events = [];
        for (const row of data?.reports ?? []) {
            if (!Array.isArray(row)) continue;
            const item = {};
            for (const name of report) if (name !== "data") item[name] = row[at[name]] ?? null;
            const part = row[at.data];
            if (item.kind === "session") {
                const values = Array.isArray(part) ? part : [];
                session.forEach((name, index) => (item[name] = values[index] ?? null));
                sessions.push(item);
            } else if (item.kind === "event") {
                item.fields = part && typeof part === "object" && !Array.isArray(part) ? part : {};
                events.push(item);
            }
        }
        return { sessions, events };
    }

    /** A report as a row of /data, for the sample data and the tests. */
    function compact(columns, item) {
        return columns.report.map((name) => {
            if (name !== "data") return item[name] ?? null;
            return item.kind === "session" ? columns.session.map((path) => item[path] ?? null) : item.fields ?? null;
        });
    }

    // A session sent again because its log grew counts once, at its highest seq.
    function latestSessions(sessions) {
        return latestBy(sessions, (session) => session.install + "|" + session.session);
    }

    // An error by its code: where, why, the step it stopped at and its
    // domains and codes. Since 0.11.1, an error says its cause and the step
    // (launcher/Sources/CartoucheFailure.swift).
    const errorCode = (event) => ["origin", "cause", "stage", "error"].map((key) => text(event.fields[key]) ?? "").join("|");

    // A file the player chose for a game that is no IPA, which the app says
    // for what it is (decision 260): the app tells it as an error, of a cause
    // of its own, and nothing went wrong in it. The page tells it with the
    // arrivals (arrivals.page.js), and counts it among no errors.
    const fileChosen = (event) => event.name === "error" && event.fields.cause === "notAnIPA";
    const wentWrong = (event) => event.name === "error" && !fileChosen(event);

    // The errors the rates count, of EVENTS: a copy that meets the same
    // error again before it opens Cartouche once more counts it once, in the
    // order its reports were made. A player who taps Sign In again and
    // again as it fails at once does not make the rate of a version by
    // themselves: in 0.16.2, one iPhone sent 263 of its 287 errors that way.
    function countedErrors(events) {
        const counted = new Set();
        for (const list of groupBy(events, (event) => event.install).values()) {
            let met = new Set();
            for (const event of [...list].sort((a, b) => (a.seq ?? 0) - (b.seq ?? 0))) {
                if (event.name === "app.opened") met = new Set();
                if (!wentWrong(event) || met.has(errorCode(event))) continue;
                met.add(errorCode(event));
                counted.add(event);
            }
        }
        return counted;
    }

    // The syncs of the saves the page counts, of an iPhone's EVENTS: a
    // game's saves that wait for a storage offline, or that fail to go,
    // count once until a sync of them ends otherwise, as a Mac tells them
    // (MacSaves). An iPhone tells them again each time Cartouche comes back:
    // in the four weeks to December 27, 62 % of the page's syncs read as a
    // storage offline, 15 % counted so. The end of a game that played behind
    // the console, which says how often its saves went meanwhile, always
    // counts.
    function countedSyncs(events) {
        const last = new Map();
        return [...events]
            .sort((a, b) => (a.seq ?? 0) - (b.seq ?? 0))
            .filter((event) => {
                const game = event.install + "|" + event.game;
                const step = text(event.fields.step);
                const again = (step === "offline" || step === "failed") && last.get(game) === step && num(event.fields.during) === null;
                last.set(game, step);
                return !again;
            });
    }

    // Cartouche Builder's reports come from a Mac: events named builder.*;
    // and the games played on a Mac, whose model is named Mac first, or
    // iMac, or VirtualMac on a virtual Mac.
    const fromMac = (report) => (typeof report.name === "string" && report.name.startsWith("builder.")) || /^(?:i|Virtual)?Mac/.test(report.device ?? "");
    // Cartouche Cloud's platform says how the builds of its Macs ended and
    // what the page that sends a game refused: events named cloud.*, of no
    // iPhone and no player's Mac.
    const fromCloud = (report) => typeof report.name === "string" && report.name.startsWith("cloud.");
    // Where a game installed on an iPhone came from: since 0.15.0, the file,
    // the kind of storage, the Mac or Cartouche Cloud (from); before,
    // whether it came from the games folder (fromStorage), or nothing.
    const originOf = (event) => text(event.fields.from) ?? (event.fields.fromStorage === true ? "storage" : event.fields.fromStorage === false ? "file" : null);
    // The latest of a list of reports, by seq.
    const lastOf = (list) => latestBy(list, () => "")[0] ?? null;
    const endOf = (session) => END_OF[session["end.kind"]] ?? "ok";
    const cadence = (session) => {
        const fps = num(session["fps.median"]);
        const target = num(session.targetFps);
        return fps !== null && target ? fps / target : null;
    };

    // The names several games of a catalog have.
    const SHARED_NAMES = new WeakMap();
    function sharedNames(catalog) {
        let shared = SHARED_NAMES.get(catalog);
        if (!shared) {
            const seen = new Set();
            shared = new Set();
            for (const [name] of Object.values(catalog.games)) (seen.has(name) ? shared : seen).add(name);
            SHARED_NAMES.set(catalog, shared);
        }
        return shared;
    }
    /** The game of a title ID, a variant's being its game's. A Switch 2
     * game, whose title ID starts with 04 as Cartouche tells it
     * (CartoucheGameLookup.swift), says so when another game has its name:
     * the Switch's, mostly. */
    function gameOf(catalog, titleId) {
        if (!titleId) return { id: null, name: null, cover: null };
        const main = catalog?.aliases?.[titleId] ?? titleId;
        const known = catalog?.games?.[main];
        if (!known) return { id: main, name: null, cover: null };
        const name = text(known[0]);
        const toTell = name !== null && main.startsWith("04") && sharedNames(catalog).has(name);
        return { id: main, name: toTell ? name + " (Switch\u00a02)" : name, cover: text(known[1]) };
    }

    function endsOf(sessions) {
        const ends = Object.fromEntries(ENDS.map((kind) => [kind, 0]));
        for (const session of sessions) ends[endOf(session)] += 1;
        ends.bad = ends.crash + ends.memory + ends.boot;
        return ends;
    }

    /** A session's slowest 5 %, from the reading of the log that takes
     * pauses out; null before it. */
    const slowest = (session) => ((num(session.reader) ?? 1) >= SLOWEST_READER ? num(session["fps.low5"]) : null);
    // Whether the session got into the game: it drew a frame.
    const drewFrames = (session) => (num(session.frames) ?? 0) > 0 || num(session["fps.median"]) !== null;
    // The median of what a measure says when something measured it: one that
    // only ever says 0, such as the GPU's busy time nxnative does not read on
    // iOS, says nothing.
    function measuredMedian(values) {
        return values.some((value) => num(value) !== null && value !== 0) ? median(values) : null;
    }
    // The rate the game asks for most, the higher one of two as often.
    function targetOf(sessions) {
        const counts = new Map();
        for (const session of sessions) {
            const target = num(session.targetFps);
            if (target) counts.set(target, (counts.get(target) ?? 0) + 1);
        }
        let found = null;
        for (const [target, count] of counts) if (!found || count > found.count || (count === found.count && target > found.target)) found = { target, count };
        return found ? found.target : null;
    }

    /** How sessions of a game ran, and the status that follows, each iPhone
     * counting once by the median of its own sessions, as on the game
     * sheets. REASONS says what took it from "playable". */
    function verdict(sessions) {
        if (!sessions.length) return null;
        const phones = [...groupBy(sessions, (session) => session.install).values()];
        const figure = (read) => median(phones.map((own) => median(own.map(read))));
        const target = targetOf(sessions);
        const fps = figure((session) => session["fps.median"]);
        const low = figure(slowest);
        const played = sessions.filter(drewFrames).length;
        const ends = endsOf(sessions);
        const badShare = ends.bad / sessions.length;
        const reasons = [];
        let status = "playable";
        if (!played) {
            status = "none";
            reasons.push({ key: "noFrame" });
        } else if (badShare >= STATUS_RULES.boots) {
            status = "boots";
            reasons.push({ key: "bad", bad: ends.bad, sessions: sessions.length });
        } else {
            if (badShare >= STATUS_RULES.issues) reasons.push({ key: "bad", bad: ends.bad, sessions: sessions.length });
            if (target && fps !== null && fps < STATUS_RULES.fps * target) reasons.push({ key: "fps", fps, target });
            if (target && low !== null && low < STATUS_RULES.slowest * target) reasons.push({ key: "slowest", low, target });
            if (reasons.length) status = "issues";
        }
        const peaks = sessions.filter(drewFrames).map((session) => num(session["memory.peakMiB"]));
        return {
            status,
            reasons,
            sessions: sessions.length,
            iphones: phones.length,
            played,
            target,
            fps,
            low,
            cadence: figure(cadence),
            stutters: figure((session) => session["stutters.perMinute"]),
            ends,
            badShare,
            peak: highest(peaks),
            minutes: sum(sessions.map((session) => session.minutes)),
        };
    }

    // The days the page shows: the window's, from the first that has a report
    // or a week before its end, whichever comes first, so that a window
    // longer than what the server holds does not open on empty days.
    function shownDays(data, reports) {
        let first = null;
        for (const report of reports) if (report.day && report.day >= data.from && (first === null || report.day < first)) first = report.day;
        if (first === null) return dayList(data.from, data.today);
        const weekBefore = dayOf(Date.parse(data.today + "T00:00:00Z") - 6 * DAY);
        const earliest = first < weekBefore ? first : weekBefore;
        return dayList(earliest < data.from ? data.from : earliest, data.today);
    }

    // What the view and the tests read, then what build and the sample data
    // sum up with.
    root.CartoucheModel = {
        ENDS, THERMAL, SHOWN, STATUSES, SLOWEST_READER, FOLD_READER, GPU_LOST_READER, ALBUM_READER, GAME_CODE,
        HOT_MINUTES, GONE_COPIES, UNCOUNTED_MINUTES, ATTENTION, FEW, expand, compact, median, dayList, gameOf,
        newestFirst, publishedIn, verdict, shownDays, shareWords,
        DAY, BAD, dayOf, text, num, sum, share, countBy, groupBy, latestBy, lastOf, mode, highest, histogram,
        cadence, originOf, errorCode, fileChosen, wentWrong, countedErrors, countedSyncs, fromMac, fromCloud, endOf, endsOf,
        drewFrames, slowest, measuredMedian, latestSessions,
    };
})(typeof window !== "undefined" ? window : globalThis);
