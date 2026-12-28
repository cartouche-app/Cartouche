// The page's sample data, with the model's names and helpers
// (model.page.js): demo, which the view (view.page.js) shows with ?demo.
(function (root) {
    "use strict";

    const { ALBUM_READER, DAY, GPU_LOST_READER, SHOWN, compact, dayList, dayOf } = root.CartoucheModel;

    // MARK: Sample data
    // The page with ?demo, or the preview: made-up reports of a dozen
    // iPhones and two Macs, as /data would send them, so that every section
    // shows something. Never mistaken for real ones: the page says so.

    const DEMO_COLUMNS = {
        report: ["kind", "day", "install", "seq", "device", "ios", "cartouche", "language", "deviceLanguage", "memoryLimitMiB", "increasedMemoryLimit", "game", "name", "data"],
        session: SHOWN,
    };
    const DEMO_GAMES = [
        ["0100000000010000", "Super Mario Odyssey"],
        ["01006BB00C6F0000", "The Legend of Zelda: Link's Awakening"],
        ["0100152000022000", "Mario Kart 8 Deluxe"],
        ["01002DA013484000", "The Legend of Zelda: Skyward Sword HD"],
        ["010012101468C000", "Metroid Prime Remastered"],
        ["0100A83022A22000", "Absolum"],
        ["010005501E68C000", "Ace Attorney Investigations Collection"],
        ["0100300012F2A000", "Advance Wars 1+2: Re-Boot Camp"],
        ["010093801237C000", "Hades"],
        ["0100E95004038000", "Xenoblade Chronicles 2"],
    ];

    function random(seed) {
        let state = seed >>> 0;
        return function () {
            state = (state + 0x6d2b79f5) >>> 0;
            let t = state;
            t = Math.imul(t ^ (t >>> 15), t | 1);
            t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
            return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
        };
    }

    function demo(days, catalog, now) {
        const rand = random(20261113);
        const pick = (list) => list[Math.floor(rand() * list.length)];
        // An abort stops in the system's pthread_kill, as on an iPhone.
        const codeCrash = (signal, pc, lr) => (signal === 6 ? { kind: "crash", signal, pc: "__pthread_kill+0x8", lr: "pthread_kill+0x10c" } : { kind: "crash", signal, pc, lr });
        const between = (low, high) => low + rand() * (high - low);
        const round = (value, digits = 1) => Math.round(value * 10 ** digits) / 10 ** digits;
        const hex = (length) => Array.from({ length }, () => Math.floor(rand() * 16).toString(16)).join("");
        const today = dayOf(now);
        const from = dayOf(now - (days - 1) * DAY);
        const dayIndex = dayList(from, today);

        // Games the catalog knows, those with covers first.
        const known = Object.entries(catalog?.games ?? {}).filter(([, entry]) => entry && entry[0]);
        const titles = DEMO_GAMES.filter(([id]) => !known.length || catalog.games[id]).map(([id]) => id);
        for (const [id, entry] of known.sort((a, b) => String(a[1][0]).localeCompare(String(b[1][0])))) {
            if (titles.length >= 10) break;
            if (!titles.includes(id) && entry[1]) titles.push(id);
        }
        while (titles.length < 6) titles.push(DEMO_GAMES[titles.length][0]);
        const profiles = titles.map((id, index) => ({
            id,
            target: index % 3 === 1 ? 30 : 60,
            quality: [0.99, 0.97, 0.9, 0.995, 0.82, 0.96, 1, 0.98, 0.93, 0.7][index % 10],
            peak: [3900, 2600, 3300, 4400, 5200, 1800, 1500, 2100, 2900, 5600][index % 10],
            risk: [0.03, 0.01, 0.06, 0.02, 0.12, 0.01, 0, 0.02, 0.04, 0.2][index % 10],
            heat: [0.25, 0.1, 0.3, 0.2, 0.45, 0.05, 0.02, 0.08, 0.15, 0.5][index % 10],
            version: ["1.3.0", "1.0.2", "3.0.1", "1.0.1", "1.0.0", "1.1.2", "1.0.0.2", "1.0.0", "1.0.11", "2.2.0"][index % 10],
        }));
        const models = ["iPhone19,4", "iPhone19,4", "iPhone19,4", "iPhone18,1", "iPhone18,1", "iPhone18,2", "iPhone19,1", "iPhone19,4", "iPhone18,1", "iPhone19,2", "iPhone19,4", "iPhone18,3"];
        const phones = models.map((device, index) => ({
            install: hex(8),
            device,
            ios: index % 5 === 3 ? "27.2" : index % 7 === 6 ? "27.4" : "27.3",
            language: index % 4 === 3 ? "en" : index === 10 ? "de" : index === 5 ? "es" : "fr",
            deviceLanguage: index % 4 === 3 ? "en" : index === 10 ? "de" : index === 5 ? "es" : index === 2 ? "pt" : "fr",
            increased: index !== 4 && index !== 9,
            // Copies that started before the window: the first of their
            // reports it holds is not one of their first three.
            seq: 40 + index,
            favourites: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9].sort(() => rand() - 0.5).slice(0, 3 + (index % 3)),
            updatedOn: dayIndex.length > 10 ? dayIndex.length - 9 + (index % 4) : 0,
            storage: index % 5 === 2 ? "sftp" : index % 6 === 5 ? "folder" : "smb",
            renewed: Math.floor(rand() * 7),
            activity: 0.35 + rand() * 0.55,
            builds: [],
            // What they say since November, drawn from nothing so that the
            // rest stays as it was.
            folders: index % 4 === 1 ? 2 : 1,
            cloud: index % 3 === 0,
            tailscale: index % 4 === 2,
            renewer: index % 6 === 4 ? "outside" : "cartouche",
        }));
        const builds = ["6c3aeb3d70a1", "f3ec8fc81e49", "0d9b6358a2c4"];
        const reports = [];
        const add = (phone, day, item) => {
            reports.push({
                install: phone.install,
                seq: phone.seq++,
                device: phone.device,
                ios: phone.ios,
                cartouche: phone.version,
                language: phone.language,
                deviceLanguage: phone.deviceLanguage,
                memoryLimitMiB: phone.increased ? 6143 : 3376,
                increasedMemoryLimit: phone.increased,
                day,
                game: null,
                name: null,
                ...item,
            });
        };
        const origins = [
            ["storage", "NSPOSIXErrorDomain 60", 5, { cause: "network", stage: "connect" }],
            ["storage", "SMBErrorDomain 2 < NSPOSIXErrorDomain 54", 3, { cause: "network", stage: "browse" }],
            ["install", "NSCocoaErrorDomain 640 < NSPOSIXErrorDomain 28", 2, { cause: "noSpace", stage: "unpacking", percent: 62, seconds: 340 }],
            ["start", "LCErrorDomain 3", 1, { cause: "other", stage: "starting" }],
            ["saves", "NSURLErrorDomain -1005", 2, { cause: "network", stage: "savesSync" }],
            ["update", "NSURLErrorDomain -1009", 1, { cause: "offline", stage: "source" }],
            ["renewal", "SideStore 1", 1, { cause: "device", stage: "ResignApp", kind: "noDevice", vpn: false, pairing: true }],
            ["signIn", "SideStore 1", 3, { cause: "device", stage: "device", kind: "noDevice", percent: 50, seconds: 21, vpn: false, pairing: true, codeAsked: true }],
            ["signIn", "SideSign.ServerError 3", 1, { cause: "appleServer", stage: "team", kind: "underlyingError", apple: -20209, percent: 25, seconds: 14, vpn: true, pairing: true, codeAsked: false }],
        ];
        const weighted = (list) => {
            const total = list.reduce((all, item) => all + item[2], 0);
            let at = rand() * total;
            for (const item of list) if ((at -= item[2]) <= 0) return item;
            return list[0];
        };

        dayIndex.forEach((day, d) => {
            for (const phone of phones) {
                phone.version = d >= phone.updatedOn ? "0.10.0" : "0.9.0";
                if (d === phone.updatedOn && d > 0) add(phone, day, { kind: "event", name: "app.updated", fields: { from: "0.9.0", to: "0.10.0" } });
                if (rand() > phone.activity) continue;
                const opens = 1 + Math.floor(rand() * 3);
                for (let o = 0; o < opens; o += 1) {
                    add(phone, day, {
                        kind: "event",
                        name: "app.opened",
                        fields: { games: phone.favourites.length + (phone.device === "iPhone19,4" ? 2 : 0), setUp: phone.install !== phones[11].install || d > 3, storage: phone.storage, saves: phone.storage === "folder" ? "none" : phone.storage, signatureDays: 7 - ((d + phone.renewed) % 7), gamesFolders: phone.folders, cloud: phone.cloud, tailscale: phone.tailscale },
                    });
                    if (rand() < 0.07) {
                        const [origin, error, , details] = weighted(origins);
                        add(phone, day, { kind: "event", name: "error", fields: { origin, error, background: origin === "storage" && rand() < 0.6, ...details } });
                    }
                }
                if ((d + phone.renewed) % 7 === 3) add(phone, day, { kind: "event", name: "account.signedIn", fields: { seconds: 18, codeAsked: true, automatic: false } });
                if ((d + phone.renewed) % 7 === 0) add(phone, day, { kind: "event", name: "signature.renewed", fields: { daysLeft: 7, via: d === phone.updatedOn ? "update" : phone.renewer } });
                const sessions = Math.floor(rand() * 3.2);
                for (let s = 0; s < sessions; s += 1) {
                    const profile = profiles[pick(phone.favourites) % profiles.length];
                    const build = d < dayIndex.length * 0.4 ? builds[2] : d < dayIndex.length * 0.75 ? builds[1] : builds[0];
                    if (!phone.builds.includes(profile.id + build)) {
                        phone.builds.push(profile.id + build);
                        add(phone, day, { kind: "event", name: "game.installed", game: profile.id, fields: { version: profile.version, nxnative: build, from: phone.storage === "folder" ? "file" : phone.builds.length % 4 === 3 ? "mac" : phone.cloud && phone.builds.length % 5 === 1 ? "cloud" : phone.storage, link: phone.builds.length % 4 === 3 ? (phone.builds.length % 8 === 3 ? "cable" : "network") : phone.storage === "smb" && phone.builds.length % 6 === 1 ? "relay" : undefined, sizeMiB: Math.round(profile.peak * 3.4 + between(-400, 400)) } });
                    }
                    const minutes = round(between(4, 70) * (rand() < 0.15 ? 2 : 1));
                    const strain = phone.device.startsWith("iPhone18") ? 0.96 : 1;
                    const ratio = Math.min(1, profile.quality * strain * between(0.95, 1.03));
                    const fps = round(profile.target * ratio, 1);
                    const crashRoll = rand();
                    const memoryTight = !phone.increased && profile.peak > 3000;
                    // What a game takes stops short of what its iPhone gives it.
                    const limit = phone.increased ? 6143 : 3376;
                    const peak = Math.round(Math.min(profile.peak * between(0.92, 1.08), limit * between(0.9, 0.99)));
                    let end = null;
                    const reader = phone.version === "0.10.0" ? ALBUM_READER : 1;
                    // Pictures in one session in twelve or so, from the length
                    // of the session: the other sample data stays as it was.
                    const tenths = Math.round(minutes * 10);
                    const album = reader >= ALBUM_READER && tenths % 12 === 0 ? { saved: 1 + (tenths % 5), failed: tenths % 7 === 0 ? 1 : 0 } : null;
                    if (crashRoll < profile.risk * (memoryTight ? 3 : 1) + 0.02) end = memoryTight || (profile.peak > 5000 && rand() < 0.6) ? { kind: "memory-likely" } : rand() < 0.15 ? { kind: "boot-failed" } : reader >= GPU_LOST_READER && rand() < 0.15 ? { kind: "crash", signal: 6, pc: "__pthread_kill+0x8", lr: "pthread_kill+0x10c", cause: "gpuLost" } : codeCrash(pick([11, 11, 11, 10, 6]), "main+0x" + pick(["1a2b3c", "4f00a8", "1a2b3c", "2c9e14"]), "main+0x" + pick(["1a2b00", "4f0010", "1a2b00"]));
                    else if (rand() < 0.12) end = { kind: "unknown" };
                    const heat = rand() < profile.heat * 2.2 ? profile.heat * between(0.6, 1.4) : 0;
                    const serious = round(minutes * heat * 0.6);
                    const critical = round(minutes * heat * heat * 0.12);
                    const fair = round(Math.max(0, minutes * between(0.15, 0.45) - serious * 0.3));
                    const nominal = round(Math.max(0, minutes - fair - serious - critical));
                    const frameP50 = round(1000 / Math.max(fps, 1), 2);
                    const stutters = Math.round(minutes * between(0.5, 4) * (1.4 - profile.quality));
                    const shaders = Math.round(stutters * between(0.45, 0.75));
                    const textures = Math.round((stutters - shaders) * between(0.4, 0.8));
                    const item = {
                        kind: "session",
                        game: profile.id,
                        session: hex(8),
                        gameVersion: profile.version,
                        nxnative: build,
                        nxnativeChanged: rand() < 0.08,
                        settings: rand() < 0.3 ? { DM_RENDER_SCALE: pick(["1.0", "0.75", "1.25"]), DM_OPMODE: "0" } : { DM_OPMODE: "0" },
                        minutes,
                        // The newer version reads the log without its pauses, the Duo's fold and a lost GPU.
                        reader,
                        frames: Math.round(minutes * 60 * fps),
                        targetFps: profile.target,
                        "fps.median": fps,
                        "fps.low5": round(fps * between(0.72, 0.93), 1),
                        "frameMs.p50": frameP50,
                        "frameMs.p95": round(frameP50 * between(1.08, 1.35), 2),
                        "frameMs.p99": round(frameP50 * between(1.5, 2.4), 2),
                        "gpuMs.p50": round(frameP50 * between(0.45, 0.7), 2),
                        "gpuMs.p95": round(frameP50 * between(0.7, 0.95), 2),
                        "gpuMs.p99": round(frameP50 * between(0.95, 1.4), 2),
                        overTargetPercent: round(between(0.5, 9) * (1.3 - ratio) * 4, 1),
                        droppedPercent: round(between(0.2, 4) * (1.25 - ratio) * 3, 1),
                        "stutters.count": stutters,
                        "stutters.perMinute": round(stutters / Math.max(minutes, 1), 1),
                        "stutters.shaders": shaders,
                        "stutters.textures": textures,
                        "stutters.other": Math.max(0, stutters - shaders - textures),
                        shaderStallMsPerMinute: Math.round(between(20, 320) * (1.3 - profile.quality)),
                        "prepare.seconds": round(between(4, 28), 2),
                        "prepare.lines": Math.round(between(2000, 16000)),
                        "cpu.watts": round(between(2.4, 5.2) * (0.7 + heat * 0.5), 1),
                        "cpu.percent": Math.round(between(120, 280)),
                        "cpu.performanceCoresPercent": Math.round(between(55, 92)),
                        gpuBusyMsPerSecond: Math.round(between(380, 760)),
                        "thermal.nominal": nominal,
                        "thermal.fair": fair,
                        "thermal.serious": serious,
                        "thermal.critical": critical,
                        "thermal.seriousAfterMinutes": serious > 0 ? round(between(8, Math.max(9, minutes * 0.8))) : null,
                        lowPowerMinutes: rand() < 0.12 ? round(minutes * between(0.2, 1)) : 0,
                        "memory.peakMiB": peak,
                        "memory.exactPeak": rand() < 0.2,
                        "memory.gpuPeakMiB": Math.round(peak * between(0.45, 0.62)),
                        "memory.lowestHeadroomMiB": Math.max(40, Math.round(limit - peak - between(0, 120))),
                        guestFile: profile.peak > 5000,
                        "upscaler.kind": profile.target === 30 ? "bilinear" : "metalfx",
                        "upscaler.gpuMs": round(profile.target === 30 ? between(0.2, 0.5) : between(0.9, 1.6), 2),
                        audioUnderrunsPerMinute: round(rand() < 0.7 ? 0 : between(0.05, 1.2), 2),
                        "display.tv": rand() < 0.04,
                        "display.foldSplit": phone.device === "iPhone19,2" && rand() < 0.7,
                        dlc: profile.id === titles[2] && rand() < 0.6,
                        mods: rand() < 0.06 ? Math.ceil(between(0, 3)) : null,
                        // Without a draw of its own, which would change every
                        // sample after it.
                        cheats: stutters % 29 === 0 ? 1 + (stutters % 4) : null,
                        // Without a draw of its own, which would change every other one.
                        "mii.heads": profile.id === titles[0] ? (minutes > 40 ? "console" : "blank") : null,
                        "album.saved": album ? album.saved : null,
                        "album.failed": album ? album.failed : null,
                    };
                    if (end) {
                        item["end.kind"] = end.kind;
                        item["end.signal"] = end.signal ?? null;
                        item["end.pc"] = end.pc ?? null;
                        item["end.lr"] = end.lr ?? null;
                        item["end.cause"] = end.cause ?? null;
                    }
                    add(phone, day, item);
                }
            }
        });

        // Two Macs with Cartouche Builder.
        const macs = [
            { install: hex(8), device: "Mac16,12", ios: "26.6", seq: 1, memoryGB: 16, cores: 10 },
            { install: hex(8), device: "Mac15,9", ios: "26.5", seq: 1, memoryGB: 24, cores: 12 },
        ];
        const addMac = (macItem, day, name, fields, game = null) => {
            reports.push({ kind: "event", install: macItem.install, seq: macItem.seq++, device: macItem.device, ios: macItem.ios, cartouche: "0.2.1", language: "fr", deviceLanguage: "fr", memoryLimitMiB: null, increasedMemoryLimit: null, day, game, name, fields });
        };
        dayIndex.forEach((day, d) => {
            macs.forEach((macItem, m) => {
                if (d === 0) addMac(macItem, day, "builder.setup", { item: "metal", result: "ready", seconds: 312 + m * 40 });
                if (rand() < 0.8) addMac(macItem, day, "builder.opened", { games: 10 + m * 4, followed: 9 + m * 3, xcode: "27.2", memoryGB: macItem.memoryGB, cores: macItem.cores, policy: m ? "nightly" : "weekly", bridge: true, remote: m === 0, menuBar: true, atLogin: true, automaticUpdates: true, schedule: true, ready: true });
                if (d % 3 === m) {
                    const built = rand() < 0.85;
                    const game = profiles[Math.floor(rand() * profiles.length)].id;
                    if (built) addMac(macItem, day, "builder.built", { seconds: Math.round(between(1800, 6200)), ipaMB: Math.round(between(900, 4200)), source: pick(["dump", "packages"]), reasons: pick(["named", "shared", "named,shared", "engine"]), nxnative: builds[0] }, game);
                    else addMac(macItem, day, "builder.failed", { seconds: Math.round(between(300, 2400)), stage: pick(["shaders", "link", "package"]), reasons: pick(["profile", "engine"]), source: "dump", nxnative: builds[0] }, game);
                    addMac(macItem, day, "builder.batch", { games: 3, built: built ? 1 : 0, failed: built ? 0 : 1, skipped: 2, stopped: 0, minutes: round(between(30, 140)), scheduled: true, state: "done", jobs: 1 });
                }
                if (d % 9 === 4) addMac(macItem, day, "builder.cleaned", { freedMB: Math.round(between(1500, 6000)), items: 3, what: "extracted" });
                if (rand() < 0.03) addMac(macItem, day, "builder.error", { origin: "check", kind: "engine", background: true });
            });
        });
        addMac(macs[0], dayIndex[Math.min(2, dayIndex.length - 1)], "builder.paired", { allowed: true });
        // Cartouche renewed on an iPhone from the first Mac, once without a
        // session Apple had ended: drawn from nothing, the rest as it was.
        dayIndex.forEach((day, d) => {
            if (d % 6 === 3) addMac(macs[0], day, "builder.renewed", { asked: d % 12 === 9, daysGiven: 6, daysLeft: 1, due: "now", link: d % 12 === 3 ? "usb" : "network", recorded: true, refreshedSession: d % 18 === 9, registeredAppId: false, seconds: 3.4 + (d % 4) / 2 });
            if (d % 12 === 8) addMac(macs[0], day, "builder.renewFailed", { asked: false, code: -22406, daysLeft: 1, due: "now", kind: "session-ended", stage: "session" });
            if (d % 12 === 8) addMac(macs[0], day, "builder.appleSignIn", { result: "signed-in", seconds: 38 });
            // Its certificate revoked elsewhere: installed again over itself.
            if (d % 14 === 11) addMac(macs[0], day, "builder.reinstalled", { asked: d % 28 === 25, daysGiven: 6, daysLeft: -1, due: "expired", link: "usb", refreshedSession: false, seconds: 46.5, updated: true });
        });

        // Their games played in nxnative's app for the Mac, read by
        // Cartouche's console: a generator of their own, the iPhones' data
        // staying as it was.
        const macRand = random(20261117);
        const macBetween = (low, high) => low + macRand() * (high - low);
        const macHex = (length) => Array.from({ length }, () => Math.floor(macRand() * 16).toString(16)).join("");
        dayIndex.forEach((day, d) => {
            macs.forEach((macItem, m) => {
                if (macRand() > 0.45) return;
                const profile = profiles[(d * 3 + m) % Math.min(4, profiles.length)];
                const minutes = round(macBetween(8, 95));
                const fps = round(profile.target * Math.min(1, profile.quality * macBetween(1, 1.05)), 1);
                const frameP50 = round(1000 / Math.max(fps, 1), 2);
                const stutters = Math.round(minutes * macBetween(0.1, 1.2) * (1.4 - profile.quality));
                const roll = macRand();
                const end = roll < 0.03 ? { kind: "crash", signal: 11 } : roll < 0.05 ? { kind: "crash", cause: "gpuLost" } : roll < 0.08 ? { kind: "unknown" } : { kind: "quit" };
                reports.push({
                    kind: "session", install: macItem.install, seq: macItem.seq++, device: macItem.device, ios: macItem.ios, cartouche: "0.2.1", language: "fr", deviceLanguage: "fr",
                    memoryLimitMiB: null, increasedMemoryLimit: null, day, game: profile.id, name: null,
                    session: macHex(8), gameVersion: profile.version, nxnative: builds[0], nxnativeChanged: false,
                    settings: { DM_FPS_TARGET: String(profile.target), DM_FULLSCREEN: "1" }, minutes, reader: GPU_LOST_READER,
                    frames: Math.round(minutes * 60 * fps), targetFps: profile.target, "fps.median": fps, "fps.low5": round(fps * macBetween(0.86, 0.98), 1),
                    "frameMs.p50": frameP50, "frameMs.p95": round(frameP50 * macBetween(1.03, 1.15), 2), "frameMs.p99": round(frameP50 * macBetween(1.2, 1.6), 2),
                    "gpuMs.p50": round(frameP50 * macBetween(0.3, 0.5), 2), "gpuMs.p95": round(frameP50 * macBetween(0.5, 0.7), 2),
                    "stutters.count": stutters, "stutters.perMinute": round(stutters / Math.max(minutes, 1), 1),
                    "memory.peakMiB": Math.round(profile.peak * macBetween(1, 1.2)), "memory.exactPeak": false,
                    "upscaler.kind": "metalfx", "upscaler.gpuMs": round(macBetween(0.6, 1.1), 2), audioUnderrunsPerMinute: 0,
                    "end.kind": end.kind, "end.signal": end.signal ?? null, "end.cause": end.cause ?? null,
                });
            });
        });

        // Four newcomers of the last days, who have not played yet: two the
        // Apple sign-in stopped, one that signed in and went no further, one
        // with a game installed.
        const newcomers = [
            { device: "iPhone18,3", steps: ["opened", "credentials"] },
            { device: "iPhone19,1", steps: ["opened", "device", "opened", "device"] },
            { device: "iPhone19,4", steps: ["opened", "signedIn"] },
            { device: "iPhone18,1", steps: ["opened", "signedIn", "setUp", "installed"] },
        ].map((newcomer, index) => ({ ...newcomer, install: hex(8), ios: "27.3", language: index % 2 ? "en" : "fr", deviceLanguage: index % 2 ? "en" : "fr", increased: true, seq: 1, version: "0.10.0" }));
        newcomers.forEach((phone, index) => {
            const day = dayIndex[Math.max(0, dayIndex.length - 1 - (index % 3))];
            const setUp = phone.steps.includes("setUp");
            for (const step of phone.steps) {
                if (step === "opened") add(phone, day, { kind: "event", name: "app.opened", fields: { games: 0, setUp, signedIn: phone.steps.includes("signedIn"), storage: "none", saves: "none", signatureDays: 7, signing: "account", certificate: phone.steps.includes("signedIn") ? "works" : "none", vpnApp: "wireGuard", vpn: index !== 1 } });
                if (step === "credentials") add(phone, day, { kind: "event", name: "error", fields: { origin: "signIn", error: "SideSign.ServerError 1", cause: "appleCredentials", stage: "credentials", kind: "incorrectCredentials", percent: 10, seconds: 6, vpn: true, pairing: true, codeAsked: false } });
                if (step === "device") add(phone, day, { kind: "event", name: "error", fields: { origin: "signIn", error: "SideStore 1", cause: "device", stage: "device", kind: "noDevice", percent: 50, seconds: 21, vpn: false, pairing: true, codeAsked: true } });
                if (step === "signedIn") add(phone, day, { kind: "event", name: "account.signedIn", fields: { seconds: 18, codeAsked: true, automatic: false } });
                if (step === "installed") add(phone, day, { kind: "event", name: "game.installed", game: profiles[0].id, fields: { version: profiles[0].version, nxnative: builds[0], from: "smb" } });
            }
        });

        // New copies of the last six weeks, two a day or so: how each was
        // signed, how far it got, and what it did at the steps the app
        // measures on the way to a first game (the model's arrivals). A
        // generator of their own, the rest staying as it was.
        const arrRand = random(20261220);
        const chance = (odds) => arrRand() < odds;
        // The steps of decisions 239, 241, 242 and 243 and Check my
        // installation, from a generator of their own: the copies, and what
        // they did before, stay as they were.
        const stepRand = random(20261221);
        const maybe = (odds) => stepRand() < odds;
        // A file chosen for a game that is no IPA (decision 260), from a
        // generator of its own too.
        const fileRand = random(20261228);
        const stepWeighted = (list) => {
            let at = stepRand() * list.reduce((all, item) => all + item[1], 0);
            for (const item of list) if ((at -= item[1]) <= 0) return item[0];
            return list[0][0];
        };
        const arrPick = (list) => list[Math.floor(arrRand() * list.length)];
        const arrHex = (length) => Array.from({ length }, () => Math.floor(arrRand() * 16).toString(16)).join("");
        const arrWeighted = (list) => {
            let at = arrRand() * list.reduce((all, item) => all + item[1], 0);
            for (const item of list) if ((at -= item[1]) <= 0) return item[0];
            return list[0][0];
        };
        // How likely a copy of each way gets a certificate that works, its
        // tunnel up once it has one, and a game.
        const ODDS = { account: [0.8, 0.75, 0.6], sidestore: [0.6, 0.55, 0.45], imported: [0.9, 0, 0.6], iphone: [0.55, 0, 0.5] };
        const recent = dayIndex.slice(-42);
        recent.forEach((day, at) => {
            const arriving = Math.floor(arrRand() * 5);
            for (let a = 0; a < arriving; a += 1) {
                const mode = arrWeighted([["account", 5], ["sidestore", 3], ["imported", 1], ["iphone", 1]]);
                const language = chance(0.7) ? "fr" : "en";
                const phone = { install: arrHex(8), device: arrPick(models), ios: "27.3", language, deviceLanguage: language, increased: true, seq: 1, version: "0.10.0" };
                const [certificateOdds, tunnelOdds, gameOdds] = ODDS[mode];
                const apple = mode === "account" || mode === "sidestore";
                const certificate = chance(certificateOdds);
                const wireGuard = apple && chance(0.6);
                const tunnel = apple && chance(certificate ? tunnelOdds : 0.25);
                const installed = certificate && chance(gameOdds);
                const played = installed && chance(0.85);
                const later = recent[Math.min(recent.length - 1, at + 1 + Math.floor(arrRand() * 6))];
                const returned = played && later !== day && chance(0.55);
                const profile = profiles[Math.floor(arrRand() * Math.min(4, profiles.length))];
                const event = (name, fields, game = null) => add(phone, day, { kind: "event", name, fields, game });
                const opened = (fields) => event("app.opened", { games: 0, setUp: false, storage: "none", saves: "none", signatureDays: 7, signing: mode, certificate: "none", ...(apple ? { vpnApp: wireGuard ? "wireGuard" : "localDevVPN", vpn: false } : {}), ...fields });
                opened({});
                if (wireGuard) {
                    event("offer.shown", { offer: "wireGuardGet", place: "guide" });
                    if (chance(0.7)) event("offer.tapped", { offer: "wireGuardGet", place: "guide" });
                    // A tunnel that came up only after the home's banner on
                    // it, once signed in, rather than right after the step.
                    const afterBanner = tunnel && certificate && maybe(0.35);
                    if (tunnel) {
                        const minutes = 1 + Math.floor(arrRand() * 25);
                        if (!afterBanner) event("offer.taken", { offer: "wireGuardGet", minutes });
                    }
                    // Add Cartouche's tunnel, and where its share sheet sent it.
                    if (maybe(0.6)) {
                        event("offer.tapped", { offer: "wireGuardAdd", place: "guide" });
                        event("offer.taken", { offer: "wireGuardAdd", kind: stepWeighted([["app", 6], ["files", 2], ["other", 1]]) });
                    }
                    // The home's banner on a tunnel that never worked, once signed in.
                    if (certificate && (!tunnel || afterBanner)) {
                        event("offer.shown", { offer: "tunnelBanner", place: "home" });
                        if (maybe(0.6)) event("offer.tapped", { offer: "tunnelBanner", place: "home" });
                        if (afterBanner) event("offer.taken", { offer: "tunnelBanner", minutes: 2 + Math.floor(stepRand() * 90) });
                    }
                }
                if (mode === "sidestore" && chance(0.4)) event("offer.tapped", { offer: "sideStorePairing", place: "guide" });
                if (mode === "iphone") {
                    event("offer.shown", { offer: "importCertificate", place: "guide" });
                    if (chance(0.75)) event("offer.tapped", { offer: "importCertificate", place: "guide" });
                    if (chance(0.25)) event("offer.tapped", { offer: "noP12", place: "guide" });
                    // Installed without its profile: the IPA to sign again with it.
                    if (!certificate && maybe(0.6)) {
                        event("offer.shown", { offer: "signWithProfile", place: "guide" });
                        if (maybe(0.6)) event("offer.tapped", { offer: "signWithProfile", place: "guide" });
                    }
                }
                // A copy a signing app signed without its app group, offered
                // the IPA for the player's own certificate; one the player's
                // SideStore installed without LiveProcess, installed again.
                if (mode === "account" && !certificate && chance(0.4)) {
                    event("offer.shown", { offer: "ownCertificateIPA", place: "setup" });
                    if (chance(0.5)) event("offer.tapped", { offer: "ownCertificateIPA", place: "setup" });
                    if (chance(0.4)) event("offer.tapped", { offer: "getInstaller", place: "setup" });
                    // The Cartouche Installer, first since decision 241.
                    if (maybe(0.8)) event("offer.tapped", { offer: "installerFirst", place: "setup" });
                }
                if (mode === "sidestore" && !certificate && chance(0.4)) event("offer.tapped", { offer: "sideStoreReinstall", place: "system" });
                if (mode === "account" && certificate) event("account.signedIn", { seconds: 15 + Math.floor(arrRand() * 30), automatic: false });
                if (!apple) event("signing.imported", { via: mode === "imported" ? "installer" : "setup", outcome: certificate ? "imported" : arrPick(["passwordNeeded", "noOwnProfile", "wrongPassword"]) });
                // Check my installation, opened by a copy now and then: its
                // links as they stood, a button under the first that broke
                // the chain, and a check again that found it set right.
                if (maybe(0.45)) {
                    const links = { signature: certificate ? "certificateWorks" : "noCertificate" };
                    if (apple) {
                        Object.assign(links, {
                            appGroup: "appGroupWorks", liveProcess: "liveProcessThere", pairing: "pairingThere", appleID: certificate ? "signedIn" : "notSignedIn",
                            tunnel: !wireGuard ? "localDevVPN" : tunnel ? "tunnelWorked" : "tunnelNeverWorked", nightly: "nightlyToMake",
                        });
                    }
                    Object.assign(links, {
                        memory: certificate ? "memoryGranted" : "memoryAfterSetup",
                        gamesFolders: installed ? "foldersReached" : "noFolder",
                        freeSpace: maybe(0.15) ? "roomShort" : "roomEnough",
                        updates: maybe(0.3) ? "updateAvailable" : "upToDate",
                    });
                    // The problems and the warnings, with the button under each.
                    const PROBLEMS = { noCertificate: "setup", notSignedIn: "setup", tunnelNeverWorked: "tunnel", roomShort: null };
                    const WARNINGS = { updateAvailable: "update" };
                    const RIGHT = { signature: "certificateWorks", appleID: "signedIn", tunnel: "tunnelWorked", updates: "upToDate" };
                    const checked = (fields) => ({
                        ...fields,
                        problems: Object.values(fields).filter((reason) => reason in PROBLEMS).length,
                        warnings: Object.values(fields).filter((reason) => reason in WARNINGS).length,
                    });
                    event("check.done", checked(links));
                    const [link, reason] = Object.entries(links).find(([, said]) => PROBLEMS[said])
                        ?? Object.entries(links).find(([, said]) => WARNINGS[said])
                        ?? [];
                    if (link && maybe(0.8)) {
                        event("check.fix", { link, fix: PROBLEMS[reason] ?? WARNINGS[reason] });
                        if (maybe(0.7)) event("check.done", checked({ ...links, [link]: RIGHT[link] }));
                    }
                }
                if (!certificate) continue;
                const setUp = !apple || tunnel;
                opened({ setUp, certificate: "works", ...(apple ? { vpn: tunnel } : {}) });
                event("offer.shown", { offer: "buildCloud", place: "guide" });
                const choice = arrWeighted([["buildCloud", 3], ["buildHaveIPA", 1.5], ["buildSkip", 3.5], [null, 2]]);
                if (choice) event("offer.tapped", { offer: choice, place: "guide" });
                // Send the steps to my Mac, and where its share sheet sent them.
                if (maybe(0.5)) {
                    event("offer.tapped", { offer: "buildSend", place: "guide" });
                    event("offer.taken", { offer: "buildSend", kind: stepWeighted([["airDrop", 5], ["message", 3], ["copy", 1], ["other", 1]]) });
                }
                // The guide's step of a games folder, and the first one chosen after it.
                if (maybe(0.8)) {
                    event("offer.shown", { offer: "folderChoose", place: "guide" });
                    if (maybe(0.6)) event("offer.tapped", { offer: "folderChoose", place: "guide" });
                    if (maybe(0.55)) event("offer.taken", { offer: "folderChoose", kind: stepWeighted([["smb", 4], ["folder", 3], ["mac", 2], ["drive", 1]]), minutes: 1 + Math.floor(stepRand() * 40) });
                }
                if (choice === "buildCloud" || chance(0.08)) {
                    event("offer.shown", { offer: "cloudSignUp", place: "cloud" });
                    if (chance(0.6)) event("offer.tapped", { offer: "cloudSignUp", place: "cloud" });
                    if (chance(0.45)) event("offer.tapped", { offer: "cloudGetCode", place: "cloud" });
                    if (chance(0.35)) {
                        event("offer.tapped", { offer: "cloudLink", place: "cloud" });
                        if (chance(0.85)) {
                            event("offer.taken", { offer: "cloudSignUp", kind: chance(0.7) ? "code" : "link" });
                            // The account's first game: sent, then built or failed.
                            if (maybe(0.75)) {
                                event("offer.taken", { offer: "buildCloud", kind: "sent" });
                                event("offer.taken", { offer: "buildCloud", kind: maybe(0.8) ? "built" : "failed" });
                            }
                        }
                    }
                }
                // A file chosen for a game that is no IPA, the player's copy of
                // it most often, and How to get a game in its message.
                if (fileRand() < 0.35) {
                    const kind = ["gameCopy", "gameCopy", "gameCopy", "notAnIPA", "packedIPA"][Math.floor(fileRand() * 5)];
                    event("error", { origin: "install", cause: "notAnIPA", kind, error: "LiveContainerSwiftUI.CartoucheInstallError 1", background: false });
                    if (kind !== "packedIPA" && fileRand() < 0.6) event("offer.tapped", { offer: "howToGetGame", place: "message" });
                }
                if (!installed) {
                    if (chance(0.4)) event("offer.tapped", { offer: "howToGetGame", place: "home" });
                    continue;
                }
                const from = arrWeighted([["cloud", 2.5], ["mac", 3], ["file", 2], ["smb", 2.5]]);
                event("game.installed", { version: profile.version, nxnative: builds[0], from, ...(from === "mac" ? { link: "network" } : {}) }, profile.id);
                if (!played) continue;
                const play = (on) => {
                    const minutes = Math.round(8 + arrRand() * 40);
                    const fps = Math.round(profile.target * profile.quality * 10) / 10;
                    add(phone, on, {
                        kind: "session", game: profile.id, session: arrHex(8), gameVersion: profile.version, nxnative: builds[0], nxnativeChanged: false,
                        settings: { DM_OPMODE: "0" }, minutes, reader: ALBUM_READER, frames: Math.round(minutes * 60 * fps), targetFps: profile.target,
                        "fps.median": fps, "fps.low5": Math.round(fps * 8.6) / 10, "memory.peakMiB": Math.round(profile.peak * 0.97),
                    });
                };
                play(day);
                if (returned) play(later);
            }
        });

        // What the versions of November say: Cartouche's own renewals and
        // those that failed, the saves synced on the iPhones, and Cartouche
        // Cloud's builds and refusals. A generator of their own, the rest
        // staying as it was.
        const novRand = random(20261124);
        const novPick = (list) => list[Math.floor(novRand() * list.length)];
        const novHex = (length) => Array.from({ length }, () => Math.floor(novRand() * 16).toString(16)).join("");
        const renewalFailures = [
            [{ cause: "device", stage: "ResignApp", kind: "noDevice", vpn: false, pairing: true }, 4],
            [{ cause: "appleServer", stage: "FetchProvisioningProfiles", kind: "underlyingError", apple: -22411, vpn: true, pairing: true }, 2],
            [{ cause: "offline", stage: "PreflightChecks", vpn: true, pairing: true }, 1],
        ];
        const savesSteps = [["send", 6], ["same", 5], ["fetch", 2], ["keep", 1], ["offline", 1]];
        const weightedOf = (list) => {
            const total = list.reduce((all, item) => all + item[1], 0);
            let at = novRand() * total;
            for (const item of list) if ((at -= item[1]) <= 0) return item[0];
            return list[0][0];
        };
        dayIndex.forEach((day, d) => {
            phones.forEach((phone, index) => {
                // The day before a signature renewed, Cartouche renewed itself.
                if (phone.renewer === "cartouche" && (d + phone.renewed) % 7 === 6) {
                    if (novRand() < 0.12) add(phone, day, { kind: "event", name: "error", fields: { origin: "renewal", error: "SideStore 1", background: true, percent: 40, seconds: 30, ...weightedOf(renewalFailures) } });
                    add(phone, day, { kind: "event", name: "renewal.done", fields: { seconds: Math.round(20 + novRand() * 50), automatic: novRand() < 0.8, vpnOpened: novRand() < 0.3 } });
                }
                if (phone.storage === "folder" || novRand() > phone.activity * 0.8) return;
                const step = weightedOf(savesSteps);
                add(phone, day, { kind: "event", name: "saves.synced", fields: { step: novPick(["fetch", "same"]), when: "before" } });
                add(phone, day, { kind: "event", name: "saves.synced", fields: { step, when: "after", during: step === "offline" ? 0 : Math.floor(novRand() * 6), duringFailed: step === "offline" ? 2 : 0 } });
                if (step === "offline" && index % 2) add(phone, day, { kind: "event", name: "error", fields: { origin: "saves", error: "NSURLErrorDomain -1001", cause: "network", stage: "savesSync", background: true } });
            });
        });
        // The Macs sync their games' saves too, and say the console's errors.
        dayIndex.forEach((day) => macs.forEach((macItem) => {
            if (novRand() < 0.5) addMac(macItem, day, "builder.saves", { step: novPick(["send", "send", "same", "fetch"]), when: novPick(["during", "during", "after", "round"]), place: "share" });
            if (novRand() < 0.05) addMac(macItem, day, "error", { origin: "storage", cause: "network", stage: "connect", background: true });
        }));
        // Two copies whose last renewal of their own failed, the signature
        // running out.
        for (const phone of [phones[1], phones[8]]) add(phone, today, { kind: "event", name: "error", fields: { origin: "renewal", error: "SideStore 1", cause: "device", stage: "ResignApp", kind: "noDevice", vpn: false, pairing: true, background: true } });
        add(phones[3], dayIndex[Math.max(0, dayIndex.length - 2)], { kind: "event", name: "signing.imported", fields: { via: "installer", outcome: "imported" } });
        add(phones[5], dayIndex[Math.max(0, dayIndex.length - 3)], { kind: "event", name: "signing.imported", fields: { via: "setup", outcome: "wrongPassword" } });

        // Cartouche Cloud's platform: how its Macs' builds ended, and what
        // the page that sends a game refused.
        const platform = { install: novHex(8), device: "CartoucheCloud1,1", ios: "0", version: "1.0", language: null, increased: null, seq: 1 };
        const addCloud = (day, name, fields, game = null) => {
            reports.push({ kind: "event", install: platform.install, seq: platform.seq++, device: platform.device, ios: platform.ios, cartouche: platform.version, language: null, memoryLimitMiB: null, increasedMemoryLimit: null, day, game, name, fields });
        };
        const cloudFailures = [
            [{ step: "build", stage: "shaders", cause: "tables" }, 3],
            [{ step: "build", stage: "link", cause: "app_build" }, 1],
            [{ step: "unpack", cause: "damaged" }, 2],
            [{ step: "fetch" }, 1],
            [{ step: "late" }, 1],
        ];
        const refusals = [[{ code: "unopened", kind: "packages" }, 4], [{ code: "heavy", kind: "packages" }, 2], [{ code: "nodump", kind: "zip" }, 2], [{ code: "credits", kind: "packages" }, 3], [{ code: "nobase", kind: "packages" }, 1], [{ code: "method", kind: "zip" }, 1]];
        dayIndex.forEach((day, d) => {
            if (d < dayIndex.length - 6 || dayIndex.length < 7) return;
            const tries = 1 + Math.floor(novRand() * 4);
            for (let t = 0; t < tries; t += 1) {
                const game = profiles[Math.floor(novRand() * Math.min(6, profiles.length))].id;
                if (novRand() < 0.78) addCloud(day, "cloud.built", { minutes: Math.round(30 + novRand() * 60), gigabytes: Math.round((2 + novRand() * 10) * 10) / 10, nxnative: builds[0], source: novPick(["nsp", "xci", "nsz"]) }, game);
                else addCloud(day, "cloud.failed", { ...weightedOf(cloudFailures), nxnative: builds[0], minutes: Math.round(5 + novRand() * 40) }, game);
            }
            if (novRand() < 0.7) addCloud(day, "cloud.refused", weightedOf(refusals));
        });

        const rows = reports
            .map((report, order) => ({ report, order }))
            .sort((a, b) => (a.report.day < b.report.day ? 1 : a.report.day > b.report.day ? -1 : b.order - a.order))
            .map(({ report }) => compact(DEMO_COLUMNS, report));
        return {
            schema: 1,
            demo: true,
            generated: new Date(now).toISOString(),
            today,
            from,
            days,
            viewer: null,
            columns: DEMO_COLUMNS,
            count: rows.length,
            truncated: false,
            received: { today: Math.round(rows.length / dayIndex.length), yesterday: Math.round(rows.length / dayIndex.length * 1.1), installsToday: 9 },
            problems: {
                waiting: 0,
                today: 1,
                github: {
                    repository: "exemple/cartouche-reports",
                    open: 2,
                    closed: 5,
                    issues: [
                        { number: 7, title: "The game does not install from the NAS.", state: "OPEN", created: new Date(now - 3 * 3600000).toISOString(), closed: null, url: null, comments: 0, labels: ["bug"] },
                        { number: 6, title: "Le jeu se ferme au bout de 20 minutes", state: "OPEN", created: new Date(now - 2 * DAY).toISOString(), closed: null, url: null, comments: 1, labels: ["bug"] },
                        { number: 5, title: "Signature renouvelée mais Cartouche dit 0 jour", state: "CLOSED", created: new Date(now - 6 * DAY).toISOString(), closed: new Date(now - 5 * DAY).toISOString(), url: null, comments: 2, labels: [] },
                        { number: 4, title: "Écran noir au lancement après la mise à jour", state: "CLOSED", created: new Date(now - 9 * DAY).toISOString(), closed: new Date(now - 7 * DAY).toISOString(), url: null, comments: 3, labels: ["bug"] },
                    ],
                },
            },
            database: { bytes: 3.2 * 1024 * 1024 + rows.length * 900, rowsRead: rows.length + 3 },
            reports: rows,
        };
    }

    root.CartoucheModel.demo = demo;
})(typeof window !== "undefined" ? window : globalThis);
