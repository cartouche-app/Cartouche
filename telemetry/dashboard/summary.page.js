// Everything the page shows, summed up from the reports /data sends, with
// the model's names and helpers (model.page.js), and the new copies week by
// week and Check my installation (arrivals.page.js): build, which the view
// (view.page.js) calls each time the period or a filter changes.
(function (root) {
    "use strict";

    const {
        ALBUM_READER, ATTENTION, BAD, FOLD_READER, GAME_CODE, GONE_COPIES, GPU_LOST_READER, HOT_MINUTES, STATUSES,
        THERMAL, UNCOUNTED_MINUTES, arrivals, cadence, countBy, countedErrors, countedSyncs, drewFrames, endOf, endsOf, errorCode,
        expand, fromCloud, fromMac, gameOf, groupBy, highest, histogram, installChecks, lastOf, latestBy, latestSessions,
        measuredMedian, median, mode, newestFirst, num, originOf, publishedIn, share, shownDays, slowest, sum, text, verdict,
    } = root.CartoucheModel;

    /** Everything the page shows, for FILTERS: { game, device, version }. */
    function build(data, catalog, filters = {}) {
        const all = expand(data);
        const days = shownDays(data, [...all.sessions, ...all.events]);
        const sessionsAll = latestSessions(all.sessions.filter((session) => !fromMac(session)));
        const phoneEvents = all.events.filter((event) => !fromMac(event) && !fromCloud(event));
        // Those the rates count, of each copy's whole window, whatever the filters.
        const counted = countedErrors(phoneEvents);
        const macEvents = all.events.filter((event) => fromMac(event) && !fromCloud(event));
        const cloudEvents = all.events.filter(fromCloud);
        const gameId = (report) => gameOf(catalog, report.game).id;
        // The versions Cartouche published first, the newest first, then
        // those it never published (publishedIn).
        const published = publishedIn(catalog);
        const publishedFirst = (a, b) => Number(published(b)) - Number(published(a)) || newestFirst(a, b);

        // What the filters offer, from the whole window.
        const phoneReports = [...sessionsAll, ...phoneEvents];
        const options = {
            games: countBy(sessionsAll, gameId).map((row) => ({ value: row.key, label: gameOf(catalog, row.key).name ?? row.key, count: row.count })),
            devices: countBy(latestBy(phoneReports, (report) => report.install), (report) => report.device).map((row) => ({ value: row.key, count: row.count })),
            versions: countBy(latestBy(phoneReports, (report) => report.install), (report) => report.cartouche).map((row) => ({ value: row.key, count: row.count, published: published(row.key) })),
        };

        const inContext = (report) => (!filters.device || report.device === filters.device) && (!filters.version || report.cartouche === filters.version);
        const sessions = sessionsAll.filter((session) => inContext(session) && (!filters.game || gameId(session) === filters.game));
        // A game picked: the iPhones that played it, with their events.
        const players = filters.game ? new Set(sessions.map((session) => session.install)) : null;
        const events = phoneEvents.filter(
            (event) => inContext(event) && (!players || players.has(event.install)) && (!filters.game || !event.game || gameId(event) === filters.game),
        );
        const reports = [...sessions, ...events];
        const iphones = latestBy(reports, (report) => report.install);
        const named = (name) => events.filter((event) => event.name === name);
        const opened = latestBy(named("app.opened"), (event) => event.install);
        const errors = named("error");

        // MARK: Days
        const byDay = new Map(days.map((day) => [day, { day, iphones: new Set(), players: new Set(), sessions: 0, minutes: 0, opens: 0, errors: 0, counted: 0, bad: 0, signedIn: 0, signInFailed: 0, cadences: [] }]));
        for (const report of reports) byDay.get(report.day)?.iphones.add(report.install);
        for (const session of sessions) {
            const day = byDay.get(session.day);
            if (!day) continue;
            day.sessions += 1;
            day.minutes += num(session.minutes) ?? 0;
            day.cadences.push(cadence(session));
            if (drewFrames(session)) day.players.add(session.install);
            if (BAD.has(endOf(session))) day.bad += 1;
        }
        for (const event of events) {
            const day = byDay.get(event.day);
            if (!day) continue;
            if (event.name === "app.opened") day.opens += 1;
            if (event.name === "error") day.errors += 1;
            if (counted.has(event)) day.counted += 1;
            if (event.name === "account.signedIn") day.signedIn += 1;
            if (event.name === "error" && event.fields.origin === "signIn") day.signInFailed += 1;
        }
        const daily = [...byDay.values()].map(({ cadences, ...day }) => ({
            ...day,
            iphones: day.iphones.size,
            players: day.players.size,
            hours: day.minutes / 60,
            cadence: median(cadences),
            signIn: day.signedIn + day.signInFailed ? day.signedIn / (day.signedIn + day.signInFailed) : null,
            errorsPer100: day.opens ? (day.counted / day.opens) * 100 : null,
        }));

        // MARK: Games
        const games = [...groupBy(sessions, gameId)]
            .map(([id, list]) => {
                const info = gameOf(catalog, id);
                const ends = endsOf(list);
                const builds = countBy(list, (session) => session.nxnative);
                const judged = verdict(list);
                return {
                    id,
                    name: info.name,
                    cover: info.cover,
                    iphones: judged.iphones,
                    sessions: list.length,
                    minutes: sum(list.map((session) => session.minutes)),
                    // Each iPhone once, by its own median, as on the sheets.
                    fps: judged.fps,
                    low5: judged.low,
                    // Sessions whose slowest 5 % waits for the second reading.
                    low5Waiting: list.filter((session) => num(session["fps.low5"]) !== null && slowest(session) === null).length,
                    target: judged.target,
                    cadence: judged.cadence,
                    stutters: judged.stutters,
                    verdict: judged,
                    models: countBy(list, (session) => session.device).map((row) => row.key),
                    peak: highest(list.map((session) => session["memory.peakMiB"])),
                    peakMedian: median(list.map((session) => session["memory.peakMiB"])),
                    tightest: list.reduce((found, session) => {
                        const peak = num(session["memory.peakMiB"]);
                        // Behind the console, the game's process had a limit of its own.
                        const limit = num(session["process.limitMiB"]) ?? num(session.memoryLimitMiB);
                        // A peak past its limit says that limit was not the game's, as
                        // Cartouche's own that a game behind the console sent in 0.12.
                        if (peak === null || !limit || peak > limit || (found && peak / limit <= found.ratio)) return found;
                        return { peak, limit, ratio: peak / limit };
                    }, null),
                    ends,
                    badShare: list.length ? ends.bad / list.length : null,
                    build: builds[0]?.key ?? null,
                    builds: builds.length,
                    version: mode(list.map((session) => session.gameVersion)),
                    hot: sum(list.map((session) => (num(session["thermal.serious"]) ?? 0) + (num(session["thermal.critical"]) ?? 0))),
                    thermalMinutes: sum(list.map((session) => THERMAL.reduce((total, state) => total + (num(session["thermal." + state]) ?? 0), 0))),
                    last: list.reduce((latest, session) => (session.day > latest ? session.day : latest), ""),
                };
            })
            .sort((a, b) => b.minutes - a.minutes || b.sessions - a.sessions);

        // MARK: Fluidity
        const targets = mode(sessions.map((session) => session.targetFps));
        const settings = [];
        const settingValues = new Map();
        let withSettings = 0;
        for (const session of sessions) {
            if (session.settings && typeof session.settings === "object" && !Array.isArray(session.settings)) {
                withSettings += 1;
                for (const [key, value] of Object.entries(session.settings)) {
                    settings.push({ install: session.install, pair: key + "=" + value });
                    if (!settingValues.has(key)) settingValues.set(key, []);
                    settingValues.get(key).push({ install: session.install, value: String(value) });
                }
            }
        }
        // The settings that differ from one session to another, each with how
        // its values split; those every session had alike only by name.
        const settingKeys = [...settingValues]
            .map(([key, list]) => {
                const values = countBy(list, (item) => item.value).map((row) => ({ value: row.key, count: row.count, installs: row.installs }));
                if (list.length < withSettings) values.push({ value: null, count: withSettings - list.length, installs: null });
                values.sort((a, b) => b.count - a.count);
                return { key, values, sessions: withSettings, top: values[0].count / withSettings };
            });
        const variedSettings = settingKeys.filter((item) => item.values.length > 1).sort((a, b) => a.top - b.top || a.key.localeCompare(b.key));
        const sameSettings = settingKeys.filter((item) => item.values.length === 1).map((item) => item.key + "=" + item.values[0].value).sort();
        const upscalers = groupBy(sessions, (session) => text(session["upscaler.kind"]));
        const fluidity = {
            sessions: sessions.length,
            frames: sum(sessions.map((session) => session.frames)),
            cadence: median(sessions.map(cadence)),
            bins: histogram(sessions.map(cadence), [
                { label: "≥ 95 %", from: 0.95, to: Infinity, tone: "good" },
                { label: "80–95 %", from: 0.8, to: 0.95, tone: "warning" },
                { label: "50–80 %", from: 0.5, to: 0.8, tone: "serious" },
                { label: "< 50 %", from: -Infinity, to: 0.5, tone: "critical" },
            ]),
            fps: median(sessions.map((session) => session["fps.median"])),
            low5: median(sessions.map(slowest)),
            low5Measured: sessions.filter((session) => slowest(session) !== null).length,
            low5Waiting: sessions.filter((session) => num(session["fps.low5"]) !== null && slowest(session) === null).length,
            target: targets,
            targets: countBy(sessions, (session) => session.targetFps),
            frameMs: ["p50", "p95", "p99"].map((p) => ({ key: p, value: median(sessions.map((session) => session["frameMs." + p])) })),
            gpuMs: ["p50", "p95", "p99"].map((p) => ({ key: p, value: median(sessions.map((session) => session["gpuMs." + p])) })),
            overTarget: median(sessions.map((session) => session.overTargetPercent)),
            dropped: median(sessions.map((session) => session.droppedPercent)),
            stutters: {
                perMinute: median(sessions.map((session) => session["stutters.perMinute"])),
                count: sum(sessions.map((session) => session["stutters.count"])),
                causes: [
                    { key: "shaders", count: sum(sessions.map((session) => session["stutters.shaders"])) },
                    { key: "textures", count: sum(sessions.map((session) => session["stutters.textures"])) },
                    { key: "other", count: sum(sessions.map((session) => session["stutters.other"])) },
                ],
            },
            shaderStall: median(sessions.map((session) => session.shaderStallMsPerMinute)),
            prepare: {
                seconds: median(sessions.map((session) => session["prepare.seconds"])),
                lines: median(sessions.map((session) => session["prepare.lines"])),
                longest: highest(sessions.map((session) => session["prepare.seconds"])),
            },
            upscaler: [...upscalers].map(([kind, list]) => ({ key: kind, count: list.length, gpuMs: median(list.map((session) => session["upscaler.gpuMs"])) }))
                .sort((a, b) => b.count - a.count),
            audio: median(sessions.map((session) => session.audioUnderrunsPerMinute)),
            audioAny: share(sessions.filter((session) => num(session.audioUnderrunsPerMinute) !== null), (session) => session.audioUnderrunsPerMinute > 0),
            settings: countBy(settings, (item) => item.pair).slice(0, 16),
            variedSettings: variedSettings.slice(0, 12),
            sameSettings,
            readers: countBy(sessions, (session) => session.reader),
            changed: share(sessions, (session) => session.nxnativeChanged),
            // On a GPU that reads no BC texture, an A16's or older: the
            // sessions whose build converts them (a fork of nxnative), and
            // of those, the ones that drew a frame.
            bcConverted: share(sessions, (session) => (text(session.bcTextures) === null ? null : session.bcTextures === "converted")),
            bcConvertedPlayed: share(sessions.filter((session) => session.bcTextures === "converted"), drewFrames),
            tv: share(sessions, (session) => session["display.tv"]),
            fold: share(sessions.filter((session) => (num(session.reader) ?? 1) >= FOLD_READER), (session) => session["display.foldSplit"]),
            dlc: share(sessions, (session) => session.dlc),
            // The sessions whose game took mods (CartoucheMods.swift):
            // their number only.
            mods: share(sessions, (session) => (num(session.mods) ?? 0) > 0),
            // The sessions whose game ran cheats (CartoucheCheats.swift):
            // their number only.
            cheats: share(sessions, (session) => (num(session.cheats) ?? 0) > 0),
            // Of the sessions whose game drew Mii heads, those that drew the
            // player's own, from their console's files (CartoucheConsoleFiles.swift).
            miiHeads: share(sessions, (session) => (session["mii.heads"] ? session["mii.heads"] === "console" : null)),
            // The sessions whose game saved a picture to its album
            // (CartoucheGameAlbum.swift), and the pictures it asked for that
            // nxnative did not save: their number only.
            album: share(sessions.filter((session) => (num(session.reader) ?? 1) >= ALBUM_READER), (session) => (num(session["album.saved"]) ?? 0) > 0),
            albumFailed: sum(sessions.map((session) => session["album.failed"])),
            gameVersions: countBy(sessions, (session) => (session.gameVersion ? (gameOf(catalog, session.game).name ?? session.game) + " " + session.gameVersion : null)).slice(0, 8),
        };

        // MARK: Heat and power
        const heat = {
            minutes: THERMAL.map((state) => ({ key: state, minutes: sum(sessions.map((session) => session["thermal." + state])) })),
            seriousAfter: median(sessions.map((session) => session["thermal.seriousAfterMinutes"])),
            hot: share(
                sessions.filter((session) => THERMAL.some((state) => num(session["thermal." + state]) !== null)),
                (session) => (num(session["thermal.serious"]) ?? 0) + (num(session["thermal.critical"]) ?? 0) > 0,
            ),
            watts: measuredMedian(sessions.map((session) => session["cpu.watts"])),
            cpu: measuredMedian(sessions.map((session) => session["cpu.percent"])),
            performanceCores: measuredMedian(sessions.map((session) => session["cpu.performanceCoresPercent"])),
            gpuBusy: measuredMedian(sessions.map((session) => session.gpuBusyMsPerSecond)),
            lowPowerMinutes: sum(sessions.map((session) => session.lowPowerMinutes)),
            lowPower: share(sessions.filter((session) => num(session.lowPowerMinutes) !== null), (session) => session.lowPowerMinutes > 0),
            playMinutes: sum(sessions.map((session) => session.minutes)),
            byGame: games
                .filter((game) => game.thermalMinutes >= HOT_MINUTES)
                .map((game) => ({ id: game.id, name: game.name, hotShare: game.hot / game.thermalMinutes, minutes: game.thermalMinutes, iphones: game.iphones }))
                .sort((a, b) => b.hotShare - a.hotShare)
                .slice(0, 8),
        };

        // MARK: Memory
        const memory = {
            peak: median(sessions.map((session) => session["memory.peakMiB"])),
            highest: highest(sessions.map((session) => session["memory.peakMiB"])),
            gpuPeak: median(sessions.map((session) => session["memory.gpuPeakMiB"])),
            headroom: median(sessions.map((session) => session["memory.lowestHeadroomMiB"])),
            lowestHeadroom: sessions.reduce((low, session) => {
                const value = num(session["memory.lowestHeadroomMiB"]);
                return value !== null && (low === null || value < low) ? value : low;
            }, null),
            exactPeak: share(sessions, (session) => session["memory.exactPeak"]),
            guestFile: share(sessions, (session) => session.guestFile),
            byGame: games
                .filter((game) => game.tightest)
                .map((game) => ({ id: game.id, name: game.name, ...game.tightest, highest: game.peak, median: game.peakMedian }))
                .sort((a, b) => b.ratio - a.ratio)
                .slice(0, 10),
            limits: countBy(iphones, (report) => report.memoryLimitMiB),
            increased: share(iphones, (report) => report.increasedMemoryLimit),
        };

        // MARK: Endings
        const crashed = sessions.filter((session) => endOf(session) === "crash");
        // A crash in the game's code by its signal and its address; one in the
        // system's, as every abort is, by its game.
        const inGameCode = (session) => GAME_CODE.test(text(session["end.pc"]) ?? "");
        const crashes = groupBy(crashed, (session) =>
            (inGameCode(session)
                ? ["code", session["end.signal"] ?? "", session["end.pc"], session["end.lr"] ?? "", session["end.cause"] ?? ""]
                : ["system", session["end.signal"] ?? "", session["end.cause"] ?? "", gameId(session) ?? ""]
            ).join("|"));
        const sessionsOfGame = new Map(countBy(sessions, gameId).map((row) => [row.key, row.count]));
        // The crashes whose log could tell a lost GPU, and those that did.
        const toldWhy = crashed.filter((session) => (num(session.reader) ?? 1) >= GPU_LOST_READER);
        const endings = {
            ends: endsOf(sessions),
            gpuLost: { count: toldWhy.filter((session) => session["end.cause"] === "gpuLost").length, read: toldWhy.length },
            byBuild: [...groupBy(sessions, (session) => session.nxnative)]
                .map(([build, list]) => ({
                    build,
                    sessions: list.length,
                    bad: endsOf(list).bad,
                    first: list.reduce((earliest, session) => (!earliest || session.day < earliest ? session.day : earliest), ""),
                    last: list.reduce((latest, session) => (session.day > latest ? session.day : latest), ""),
                }))
                .sort((a, b) => (b.last > a.last ? 1 : b.last < a.last ? -1 : b.sessions - a.sessions))
                .slice(0, 8),
            // The widest first: a crash on many iPhones before one an iPhone
            // met again and again.
            crashes: [...crashes.values()]
                .map((list) => {
                    const code = inGameCode(list[0]);
                    const game = code ? null : gameId(list[0]);
                    return {
                        signal: num(list[0]["end.signal"]),
                        pc: text(list[0]["end.pc"]),
                        lr: text(list[0]["end.lr"]),
                        cause: text(list[0]["end.cause"]),
                        where: code ? "code" : "system",
                        game,
                        count: list.length,
                        // The sessions of its game, for a crash told by its game.
                        of: game ? sessionsOfGame.get(game) ?? null : null,
                        iphones: new Set(list.map((session) => session.install)).size,
                        games: [...new Set(list.map(gameId).filter(Boolean))],
                        builds: [...new Set(list.map((session) => session.nxnative).filter(Boolean))],
                        versions: [...new Set(list.map((session) => session.cartouche).filter(Boolean))].sort(publishedFirst),
                        last: list.reduce((latest, session) => (session.day > latest ? session.day : latest), ""),
                    };
                })
                .sort((a, b) => b.iphones - a.iphones || b.count - a.count || (b.last > a.last ? 1 : b.last < a.last ? -1 : 0))
                .slice(0, 60),
        };

        // MARK: Devices
        // A change of version is an update from a version Cartouche
        // published to a newer one; the others, an older version installed
        // again or a version it never published, are said apart.
        const changes = named("app.updated");
        const isUpdate = (event) => published(text(event.fields.from)) && published(text(event.fields.to)) && newestFirst(event.fields.to, event.fields.from) < 0;
        const updates = changes.filter(isUpdate);
        const moves = changes.filter((event) => !isUpdate(event));
        const changeOf = (event) => (text(event.fields.from) && text(event.fields.to) ? event.fields.from + " → " + event.fields.to : null);
        const renewals = named("signature.renewed");
        const devices = {
            iphones: iphones.length,
            models: countBy(iphones, (report) => report.device),
            ios: countBy(iphones, (report) => report.ios),
            versions: countBy(iphones, (report) => report.cartouche)
                .map((row) => ({ ...row, published: published(row.key) }))
                .sort((a, b) => Number(b.published) - Number(a.published) || b.count - a.count || newestFirst(a.key, b.key)),
            languages: countBy(iphones, (report) => report.language),
            deviceLanguages: countBy(iphones, (report) => report.deviceLanguage),
            storage: countBy(opened, (event) => text(event.fields.storage)),
            saves: countBy(opened, (event) => text(event.fields.saves)),
            games: histogram(
                opened.map((event) => num(event.fields.games)),
                [
                    { label: "0", from: 0, to: 1 },
                    { label: "1–2", from: 1, to: 3 },
                    { label: "3–5", from: 3, to: 6 },
                    { label: "6–10", from: 6, to: 11 },
                    { label: "> 10", from: 11, to: Infinity },
                ],
            ),
            setUp: share(opened, (event) => event.fields.setUp),
            // A free Apple ID's signature lasts 7 days; the player's own
            // certificate's or a paid account's, as long as its profile, up
            // to a year.
            signature: histogram(
                opened.map((event) => num(event.fields.signatureDays)),
                [
                    { label: "0 ou 1 j", from: -Infinity, to: 2, tone: "critical" },
                    { label: "2 ou 3 j", from: 2, to: 4, tone: "warning" },
                    { label: "4 à 7 j", from: 4, to: 8, tone: "good" },
                    { label: "plus de 7 j", from: 8, to: Infinity, tone: "lasting" },
                ],
            ),
            opens: named("app.opened").length,
            updates: countBy(updates, changeOf),
            moves: countBy(moves, changeOf),
            renewals: renewals.length,
            renewalDays: median(renewals.map((event) => event.fields.daysLeft)),
        };

        // MARK: Installs
        const installed = named("game.installed");
        const installs = {
            count: installed.length,
            iphones: new Set(installed.map((event) => event.install)).size,
            byGame: countBy(installed, (event) => gameId(event) ?? "?").map((row) => ({ ...row, name: gameOf(catalog, row.key).name })).slice(0, 12),
            versions: countBy(installed, (event) => (text(event.fields.version) ? (gameOf(catalog, event.game).name ?? event.game ?? "?") + " " + event.fields.version : null)).slice(0, 8),
            builds: countBy(installed, (event) => text(event.fields.nxnative)).slice(0, 6),
            // Where they came from, and how the Mac was reached for those of the
            // Mac: through the cable or the network (link), from the version
            // that brings the cable.
            from: countBy(installed, originOf),
            fromKnown: installed.filter((event) => originOf(event) !== null).length,
            link: countBy(installed.filter((event) => originOf(event) === "mac"), (event) => text(event.fields.link)),
            // A game of a NAS that the player's Mac read on its Ethernet and
            // passed on through the cable (link relay, decision 162).
            relayed: installed.filter((event) => originOf(event) !== "mac" && event.fields.link === "relay").length,
            // A copy from another games folder than the first, offered as the
            // first did not answer (folder, from the version that brings
            // several games folders).
            otherFolder: share(installed.filter((event) => text(event.fields.folder)), (event) => event.fields.folder === "other"),
            size: median(installed.map((event) => event.fields.sizeMiB)),
        };

        // MARK: Renewals
        // Cartouche's signature: what renewed it, seen at the next start
        // (signature.renewed, its via from the version of November 13),
        // Cartouche's own renewals that went through (renewal.done) and those
        // that failed (errors at renewal), and how many days each copy had
        // left as it last opened. A copy whose last renewal of its own
        // failed this week, with no signature renewed since, may run out.
        const renewedList = named("signature.renewed");
        const renewalsDone = named("renewal.done");
        const renewalErrors = errors.filter((event) => event.fields.origin === "renewal");
        const updateErrors = errors.filter((event) => event.fields.origin === "update");
        const renewalCopies = [...groupBy([...renewalsDone, ...renewalErrors, ...renewedList], (event) => event.install).values()];
        // A signature lasts seven days: a failure older than that, the copy
        // silent since, is a copy gone.
        const lastWeek = new Set(days.slice(-7));
        const stuckRenewing = renewalCopies.filter((list) => lastOf(list)?.name === "error" && lastWeek.has(lastOf(list).day));
        const renewalWhy = (event) => (text(event.fields.stage) ?? "") + "|" + (text(event.fields.cause) ?? "unknown");
        const triedRenewing = new Set([...renewalsDone, ...renewalErrors].map((event) => event.install));
        // Cartouche for Mac's renewals of Cartouche on the iPhones it reaches
        // (builder.renewed, builder.renewFailed), its installs over it once
        // its certificate is gone (builder.reinstalled, and builder.renewFailed
        // with its how "install"), and its sign-ins to Apple
        // (builder.appleSignIn), from the version that brings them.
        const macNamed = (name) => macEvents.filter((event) => event.name === name);
        const macRenewed = macNamed("builder.renewed");
        const macRenewFailed = macNamed("builder.renewFailed");
        const macReinstalled = macNamed("builder.reinstalled");
        const macReinstallFailed = macRenewFailed.filter((event) => event.fields.how === "install");
        const renewalsView = {
            renewed: renewedList.length,
            renewedCopies: new Set(renewedList.map((event) => event.install)).size,
            via: countBy(renewedList, (event) => text(event.fields.via) ?? "unsaid"),
            done: renewalsDone.length,
            automatic: share(renewalsDone, (event) => event.fields.automatic),
            seconds: median(renewalsDone.map((event) => event.fields.seconds)),
            vpnOpened: share(renewalsDone, (event) => event.fields.vpnOpened),
            // The copies that tried to renew by themselves, and those that did.
            tried: triedRenewing.size,
            through: new Set(renewalsDone.map((event) => event.install)).size,
            failed: renewalErrors.length,
            failedCopies: new Set(renewalErrors.map((event) => event.install)).size,
            background: share(renewalErrors, (event) => event.fields.background),
            why: countBy(renewalErrors, renewalWhy).map((row) => ({ ...row, stage: row.key.split("|")[0] || null, cause: row.key.split("|")[1] })),
            stuck: stuckRenewing.length,
            // The cause most of the copies stuck met.
            stuckCause: countBy(stuckRenewing.map((list) => ({ install: list[0].install, cause: text(lastOf(list).fields.cause) ?? "unknown" })), (item) => item.cause)[0] ?? null,
            signature: devices.signature,
            low: opened.filter((event) => num(event.fields.signatureDays) !== null && event.fields.signatureDays <= 1).length,
            daily: days.map((day) => ({
                day,
                renewed: renewedList.filter((event) => event.day === day).length,
                failed: renewalErrors.filter((event) => event.day === day).length,
            })),
            updates: {
                count: updates.length,
                copies: new Set(updates.map((event) => event.install)).size,
                moves: moves.length,
                failed: updateErrors.length,
                failedCopies: new Set(updateErrors.map((event) => event.install)).size,
                byCause: countBy(updateErrors, (event) => text(event.fields.cause) ?? "unknown"),
            },
            imported: countBy(named("signing.imported"), (event) => text(event.fields.outcome) ?? "unknown"),
            mac: {
                done: macRenewed.length,
                macs: new Set(macRenewed.map((event) => event.install)).size,
                asked: share(macRenewed, (event) => event.fields.asked),
                seconds: median(macRenewed.map((event) => event.fields.seconds)),
                cable: share(macRenewed, (event) => (text(event.fields.link) ? event.fields.link === "usb" : null)),
                failed: macRenewFailed.length,
                failedMacs: new Set(macRenewFailed.map((event) => event.install)).size,
                kinds: countBy(macRenewFailed, (event) => text(event.fields.kind) ?? "unknown"),
                reinstalled: macReinstalled.length,
                reinstalledAsked: share(macReinstalled, (event) => event.fields.asked),
                reinstallFailed: macReinstallFailed.length,
                signIns: countBy(macNamed("builder.appleSignIn"), (event) => text(event.fields.result) ?? "unknown"),
            },
        };

        // MARK: Errors
        const codeOf = errorCode;
        const codes = groupBy(errors, codeOf);
        // The versions Cartouche published that the window heard from, the
        // newest first, and those each error was seen in, whatever the
        // filters: an error only the newest version made, when older ones
        // sent reports too, came with it. A version never published, a copy
        // built or signed elsewhere, says nothing of them.
        const allVersions = [...new Set(phoneReports.map((report) => report.cartouche).filter(published))].sort(newestFirst);
        const newest = allVersions.length > 1 ? allVersions[0] : null;
        const seenIn = new Map();
        for (const event of phoneEvents) {
            if (event.name !== "error" || !published(event.cartouche)) continue;
            const key = codeOf(event);
            if (!seenIn.has(key)) seenIn.set(key, new Set());
            seenIn.get(key).add(event.cartouche);
        }
        const newIn = (key) => (newest && seenIn.get(key)?.size === 1 && seenIn.get(key).has(newest) ? newest : null);
        // Whether the newest version still sends an error: new in it, still
        // there, or gone from it, once enough copies run it to tell; null
        // when it cannot tell.
        const newestCopies = newest ? new Set(phoneReports.filter((report) => report.cartouche === newest).map((report) => report.install)).size : 0;
        const stateIn = (key) => {
            const seen = seenIn.get(key);
            if (!newest || !seen) return null;
            if (seen.has(newest)) return seen.size === 1 ? "new" : "still";
            return newestCopies >= GONE_COPIES ? "gone" : null;
        };
        const STATE_ORDER = { new: 0, still: 0, gone: 2 };
        const signInErrors = errors.filter((event) => event.fields.origin === "signIn");
        const signedIn = named("account.signedIn");
        const errorsView = {
            count: errors.length,
            iphones: new Set(errors.map((event) => event.install)).size,
            background: share(errors, (event) => event.fields.background),
            byOrigin: countBy(errors, (event) => text(event.fields.origin) ?? "?"),
            byCause: countBy(errors, (event) => text(event.fields.cause) ?? "unknown"),
            signIn: {
                succeeded: signedIn.length,
                failed: signInErrors.length,
                iphones: new Set(signInErrors.map((event) => event.install)).size,
                byStage: countBy(signInErrors, (event) => text(event.fields.stage) ?? "unknown"),
                byCause: countBy(signInErrors, (event) => text(event.fields.cause) ?? "unknown"),
                vpn: share(signInErrors, (event) => event.fields.vpn),
                pairing: share(signInErrors, (event) => event.fields.pairing),
                codeAsked: share(signInErrors, (event) => event.fields.codeAsked),
                automatic: share(signInErrors, (event) => event.fields.automatic),
                seconds: median(signInErrors.map((event) => event.fields.seconds)),
                secondsOk: median(signedIn.map((event) => event.fields.seconds)),
            },
            // Those the newest version still sends first, then those it no
            // longer sends; and the errors most iPhones met first: one iPhone
            // that tries again and again weighs less than many that each met
            // it once.
            newest,
            byCode: [...codes]
                .map(([key, list]) => ({
                    origin: text(list[0].fields.origin),
                    cause: text(list[0].fields.cause),
                    stage: text(list[0].fields.stage),
                    kind: mode(list.map((event) => text(event.fields.kind))),
                    error: text(list[0].fields.error),
                    count: list.length,
                    iphones: new Set(list.map((event) => event.install)).size,
                    versions: [...new Set(list.map((event) => event.cartouche).filter(Boolean))].sort(publishedFirst),
                    newIn: newIn(key),
                    state: stateIn(key),
                    // The newest published version that sent it, whatever the filters.
                    lastIn: [...(seenIn.get(key) ?? [])].sort(newestFirst)[0] ?? null,
                    background: share(list, (event) => event.fields.background),
                    first: list.reduce((earliest, event) => (!earliest || event.day < earliest ? event.day : earliest), ""),
                    last: list.reduce((latest, event) => (event.day > latest ? event.day : latest), ""),
                }))
                .sort((a, b) => (STATE_ORDER[a.state] ?? 1) - (STATE_ORDER[b.state] ?? 1) || b.iphones - a.iphones || b.count - a.count)
                .slice(0, 60),
            byVersion: [...groupBy(events.filter((event) => event.name === "error" || event.name === "app.opened"), (event) => event.cartouche)]
                .map(([version, list]) => ({
                    version,
                    published: published(version),
                    errors: list.filter((event) => event.name === "error").length,
                    counted: list.filter((event) => counted.has(event)).length,
                    opens: list.filter((event) => event.name === "app.opened").length,
                }))
                .sort((a, b) => publishedFirst(a.version, b.version))
                .slice(0, 8),
        };

        // MARK: Cartouche Builder
        const mac = (name) => macEvents.filter((event) => event.name === name && (!filters.game || !event.game || gameId(event) === filters.game));
        const macs = latestBy(macEvents, (event) => event.install);
        const builderOpened = latestBy(mac("builder.opened"), (event) => event.install);
        const built = mac("builder.built");
        const failed = mac("builder.failed");
        const batches = mac("builder.batch");
        const setups = mac("builder.setup");
        const cleaned = mac("builder.cleaned");
        const paired = mac("builder.paired");
        const reasons = (list) => countBy(list.flatMap((event) => (text(event.fields.reasons) ?? "").split(",").filter(Boolean).map((reason) => ({ install: event.install, reason }))), (item) => item.reason);
        // A game of a Mac. A player who builds a failing game again and again
        // sends a failure each time: a commit counts each game of each Mac
        // once, at its last try with it, and says apart how many tries failed.
        const gameOfMac = (event) => event.install + "|" + gameId(event);
        // When each game of each Mac first built (its seq). A failure after it
        // is a regression: a game that built on that Mac and no longer does,
        // what a commit nxnative broke does to the games it touches, where a
        // game that never built may fail for its own files.
        const firstBuilt = new Map();
        for (const event of built) {
            const key = gameOfMac(event);
            if (!firstBuilt.has(key) || (event.seq ?? 0) < firstBuilt.get(key)) firstBuilt.set(key, event.seq ?? 0);
        }
        const regressed = (event) => firstBuilt.has(gameOfMac(event)) && firstBuilt.get(gameOfMac(event)) < (event.seq ?? 0);
        const builder = {
            macs: macs.length,
            events: macEvents.length,
            versions: countBy(macs, (event) => event.cartouche),
            macos: countBy(macs, (event) => event.ios),
            languages: countBy(macs, (event) => event.language),
            deviceLanguages: countBy(macs, (event) => event.deviceLanguage),
            xcode: countBy(builderOpened, (event) => text(event.fields.xcode)),
            hardware: countBy(builderOpened, (event) => (num(event.fields.memoryGB) ? event.fields.memoryGB + " Go" + (num(event.fields.cores) ? ", " + event.fields.cores + " cœurs" : "") : null)),
            // The games of the Macs that have some: a Mac that has not found its
            // games yet says 0 of 0.
            followed: median(builderOpened.filter((event) => num(event.fields.games) > 0).map((event) => event.fields.followed)),
            games: median(builderOpened.filter((event) => num(event.fields.games) > 0).map((event) => event.fields.games)),
            withGames: builderOpened.filter((event) => num(event.fields.games) > 0).length,
            ready: share(builderOpened, (event) => event.fields.ready),
            policy: countBy(builderOpened, (event) => text(event.fields.policy)),
            switches: ["bridge", "remote", "menuBar", "atLogin", "automaticUpdates", "schedule"].map((key) => ({ key, value: share(builderOpened, (event) => event.fields[key]) })),
            built: {
                count: built.length,
                seconds: median(built.map((event) => event.fields.seconds)),
                ipaMB: median(built.map((event) => event.fields.ipaMB)),
                sources: countBy(built, (event) => text(event.fields.source)),
                reasons: reasons(built),
                games: countBy(built, (event) => gameId(event)).map((row) => ({ ...row, name: gameOf(catalog, row.key).name })).slice(0, 8),
            },
            failed: {
                count: failed.length,
                // The games of Macs the failures are of, and those Macs.
                macGames: new Set(failed.map(gameOfMac)).size,
                macs: new Set(failed.map((event) => event.install)).size,
                stages: countBy(failed, (event) => text(event.fields.stage)),
                // The step and what the Builder found there: "shader split",
                // tables.
                whys: countBy(failed, (event) => (text(event.fields.stage) ?? "?") + "|" + (text(event.fields.cause) ?? "")).map((row) => ({ ...row, stage: row.key.split("|")[0], cause: row.key.split("|")[1] || null })),
                reasons: reasons(failed),
                games: countBy(failed, (event) => gameId(event)).map((row) => ({ ...row, name: gameOf(catalog, row.key).name })).slice(0, 8),
            },
            // What each nxnative commit gave the Macs that built with it, the
            // latest days first: each game of each Mac once, as its last try
            // with the commit ended. A commit nxnative broke fails games that
            // built before, on several Macs (regressions); a game a Mac never
            // built, tried again and again, is one failure of that Mac's.
            byCommit: [...groupBy([...built, ...failed], (event) => text(event.fields.nxnative))]
                .map(([commit, list]) => {
                    const last = latestBy(list, gameOfMac);
                    const ok = last.filter((event) => event.name === "builder.built");
                    const ko = last.filter((event) => event.name === "builder.failed");
                    const back = ko.filter(regressed);
                    return {
                        commit,
                        built: ok.length,
                        failed: ko.length,
                        tries: list.filter((event) => event.name === "builder.failed").length,
                        regressions: back.length,
                        regressedMacs: new Set(back.map((event) => event.install)).size,
                        macs: new Set(list.map((event) => event.install)).size,
                        failedMacs: new Set(ko.map((event) => event.install)).size,
                        games: new Set(list.map((event) => gameId(event)).filter(Boolean)).size,
                        stage: mode(ko.map((event) => text(event.fields.stage))),
                        first: list.reduce((earliest, event) => (!earliest || event.day < earliest ? event.day : earliest), ""),
                        last: list.reduce((latest, event) => (event.day > latest ? event.day : latest), ""),
                    };
                })
                .sort((a, b) => (b.last > a.last ? 1 : b.last < a.last ? -1 : b.built + b.failed - (a.built + a.failed)))
                .slice(0, 10),
            batches: {
                count: batches.length,
                minutes: median(batches.map((event) => event.fields.minutes)),
                built: sum(batches.map((event) => event.fields.built)),
                failed: sum(batches.map((event) => event.fields.failed)),
                skipped: sum(batches.map((event) => event.fields.skipped)),
                stopped: sum(batches.map((event) => event.fields.stopped)),
                scheduled: share(batches, (event) => event.fields.scheduled),
            },
            setup: [...groupBy(setups, (event) => text(event.fields.item))]
                .map(([item, list]) => ({ item, count: list.length, ready: list.filter((event) => event.fields.result === "ready").length, seconds: median(list.map((event) => event.fields.seconds)) }))
                .sort((a, b) => b.count - a.count),
            cleaned: { count: cleaned.length, freedMB: sum(cleaned.map((event) => event.fields.freedMB)) },
            paired: { count: paired.length, allowed: share(paired, (event) => event.fields.allowed) },
            errors: countBy(mac("builder.error"), (event) => [text(event.fields.origin), text(event.fields.kind) ?? text(event.fields.error), text(event.fields.exception), text(event.fields.where), text(event.fields.git), text(event.fields.gitEnded), text(event.fields.gitReason)].filter(Boolean).join(" · ") || "?").slice(0, 8),
            // The errors Cartouche's console on the Mac showed, as the
            // iPhone's (error), from the version that sends them.
            console: countBy(mac("error"), (event) => (text(event.fields.origin) ?? "?") + "|" + (text(event.fields.cause) ?? "unknown")).map((row) => ({ ...row, origin: row.key.split("|")[0], cause: row.key.split("|")[1] })).slice(0, 8),
            updates: countBy(mac("builder.updated"), (event) => (text(event.fields.from) && text(event.fields.to) ? event.fields.from + " → " + event.fields.to : null)),
            daily: days.map((day) => ({
                day,
                built: built.filter((event) => event.day === day).length,
                failed: failed.filter((event) => event.day === day).length,
            })),
        };

        // MARK: Storage and saves
        // Where each copy keeps its games and saves, as it last opened; the
        // saves kept in step, on the iPhones (saves.synced, from the version
        // that sends it, those that wait counted once) and on the Macs
        // (builder.saves); and what failed there.
        const savesPhone = countedSyncs(named("saves.synced"));
        const savesMac = mac("builder.saves");
        const storageErrors = errors.filter((event) => event.fields.origin === "storage");
        const savesErrors = errors.filter((event) => event.fields.origin === "saves" || event.fields.origin === "cloud");
        const foldersSaid = opened.filter((event) => num(event.fields.gamesFolders) !== null);
        const storage = {
            games: devices.storage,
            savesKind: devices.saves,
            folders: countBy(foldersSaid, (event) => (event.fields.gamesFolders >= 3 ? "3+" : String(event.fields.gamesFolders))),
            foldersKnown: foldersSaid.length,
            tailscale: share(opened, (event) => event.fields.tailscale),
            errors: {
                count: storageErrors.length,
                copies: new Set(storageErrors.map((event) => event.install)).size,
                background: share(storageErrors, (event) => event.fields.background),
                byCause: countBy(storageErrors, (event) => text(event.fields.cause) ?? "unknown"),
            },
            saves: {
                count: savesPhone.length + savesMac.length,
                iphones: new Set(savesPhone.map((event) => event.install)).size,
                macs: new Set(savesMac.map((event) => event.install)).size,
                steps: countBy([...savesPhone, ...savesMac], (event) => text(event.fields.step) ?? "unknown"),
                moments: countBy([...savesPhone, ...savesMac], (event) => text(event.fields.when) ?? "unknown"),
                // Copies sent while a game played, the iPhone's counted at the
                // game's end, the Mac's one by one.
                during: sum(savesPhone.map((event) => event.fields.during)) + savesMac.filter((event) => event.fields.when === "during").length,
                duringFailed: sum(savesPhone.map((event) => event.fields.duringFailed)),
                errors: savesErrors.length,
                errorCopies: new Set(savesErrors.map((event) => event.install)).size,
                byCause: countBy(savesErrors, (event) => text(event.fields.cause) ?? "unknown"),
            },
        };

        // MARK: Cartouche Cloud
        // The builds of the platform's Macs (cloud.built, cloud.failed), each
        // failure with the step the Mac stopped at and, at the build itself,
        // the Builder's own stage and cause; what the page that sends a game
        // refused (cloud.refused); and, on the iPhones, the games installed
        // from it and the installs that failed.
        const cloudOf = (name) => cloudEvents.filter((event) => event.name === name && (!filters.game || !event.game || gameId(event) === filters.game));
        const cloudBuilt = cloudOf("cloud.built");
        const cloudFailed = cloudOf("cloud.failed");
        const cloudRefused = cloudOf("cloud.refused");
        const cloudWhy = (event) => [text(event.fields.step) ?? "?", text(event.fields.stage) ?? "", text(event.fields.cause) ?? ""].join("|");
        const fromCloudInstalls = installed.filter((event) => originOf(event) === "cloud");
        const cloudInstallErrors = errors.filter((event) => event.fields.origin === "install" && event.fields.from === "cloud");
        const cloudGames = [...groupBy([...cloudBuilt, ...cloudFailed], (event) => gameId(event))]
            .map(([id, list]) => ({ id, name: gameOf(catalog, id).name, built: list.filter((event) => event.name === "cloud.built").length, failed: list.filter((event) => event.name === "cloud.failed").length }))
            .sort((a, b) => b.built + b.failed - (a.built + a.failed));
        const cloud = {
            events: cloudEvents.length,
            built: cloudBuilt.length,
            failed: cloudFailed.length,
            minutes: median(cloudBuilt.map((event) => event.fields.minutes)),
            gigabytes: median(cloudBuilt.map((event) => event.fields.gigabytes)),
            why: [...groupBy(cloudFailed, cloudWhy)]
                .map(([key, list]) => {
                    const [step, stage, cause] = key.split("|");
                    return {
                        key, step, stage: stage || null, cause: cause || null, count: list.length,
                        games: new Set(list.map((event) => gameId(event)).filter(Boolean)).size,
                        commit: mode(list.map((event) => text(event.fields.nxnative))),
                        last: list.reduce((latest, event) => (event.day > latest ? event.day : latest), ""),
                    };
                })
                .sort((a, b) => b.count - a.count || (b.last > a.last ? 1 : -1)),
            games: cloudGames.slice(0, 10),
            commits: countBy(cloudBuilt, (event) => text(event.fields.nxnative)).slice(0, 5),
            refused: countBy(cloudRefused, (event) => text(event.fields.code) ?? "unknown"),
            refusedKinds: countBy(cloudRefused, (event) => text(event.fields.kind)),
            refusedCount: cloudRefused.length,
            iphone: {
                installs: fromCloudInstalls.length,
                copies: new Set(fromCloudInstalls.map((event) => event.install)).size,
                linked: share(opened, (event) => event.fields.cloud),
                failed: cloudInstallErrors.length,
                byCause: countBy(cloudInstallErrors, (event) => text(event.fields.cause) ?? "unknown"),
            },
            daily: days.map((day) => ({
                day,
                built: cloudBuilt.filter((event) => event.day === day).length,
                failed: cloudFailed.filter((event) => event.day === day).length,
                refused: cloudRefused.filter((event) => event.day === day).length,
            })),
        };

        // MARK: Games played on a Mac
        // In nxnative's app for the Mac, read by Cartouche's console in its
        // log: apart from the iPhones', which they would read as, each Mac
        // counting once by the median of its own sessions. A game picked
        // filters them too; a model or a version is an iPhone's.
        const macSessions = latestSessions(all.sessions.filter((session) => fromMac(session) && (!filters.game || gameId(session) === filters.game)));
        const macGames = [...groupBy(macSessions, gameId)]
            .map(([id, list]) => {
                const info = gameOf(catalog, id);
                const judged = verdict(list);
                const builds = countBy(list, (session) => session.nxnative);
                return {
                    id,
                    name: info.name,
                    cover: info.cover,
                    macs: judged.iphones,
                    sessions: list.length,
                    minutes: sum(list.map((session) => session.minutes)),
                    fps: judged.fps,
                    low5: judged.low,
                    target: judged.target,
                    cadence: judged.cadence,
                    stutters: judged.stutters,
                    verdict: judged,
                    models: countBy(list, (session) => session.device).map((row) => row.key),
                    peak: judged.peak,
                    ends: judged.ends,
                    badShare: judged.badShare,
                    gpuLost: list.filter((session) => session["end.cause"] === "gpuLost").length,
                    build: builds[0]?.key ?? null,
                    builds: builds.length,
                    last: list.reduce((latest, session) => (session.day > latest ? session.day : latest), ""),
                };
            })
            .sort((a, b) => b.minutes - a.minutes || b.sessions - a.sessions);
        const macPlay = {
            sessions: macSessions.length,
            macs: new Set(macSessions.map((session) => session.install)).size,
            minutes: sum(macSessions.map((session) => session.minutes)),
        };

        const eventNames = countBy(events, (event) => text(event.name));

        // MARK: Journey
        // How far each copy of Cartouche got, from its first start to playing
        // on a second day, whatever game is picked. Each step needs the one
        // before it, so a copy that reached a step reached those before, even
        // one an older version did not report: 0.11.0 sent no sign-in, and
        // until 0.11.2 a copy said whether it was set up before it had checked
        // its certificate.
        const STEPS = ["opened", "signedIn", "setUp", "installed", "played", "returned"];
        const OWN_CERTIFICATE = ["imported", "iphone"];
        const journeyReports = phoneReports.filter(inContext);
        const copies = [...groupBy(journeyReports, (report) => report.install)].map(([install, list]) => {
            const opened = list.filter((report) => report.name === "app.opened");
            const playedDays = new Set(list.filter((report) => report.kind === "session" && drewFrames(report)).map((report) => report.day));
            const said = {
                opened: true,
                // With the player's own certificate, by the Cartouche Installer or on the iPhone, there is no Apple ID to sign in with.
                signedIn: list.some((report) => report.name === "account.signedIn") || opened.some((event) => event.fields.signedIn === true || OWN_CERTIFICATE.includes(event.fields.signing)),
                setUp: opened.some((event) => event.fields.setUp === true),
                installed: list.some((report) => report.name === "game.installed"),
                played: playedDays.size > 0,
                returned: playedDays.size > 1,
            };
            const furthest = STEPS.reduce((last, key, index) => (said[key] ? index : last), 0);
            const reached = Object.fromEntries(STEPS.map((key, index) => [key, index <= furthest]));
            const failures = list.filter((report) => report.name === "error");
            return { install, reached, furthest, failures, signInFailed: failures.some((event) => event.fields.origin === "signIn") };
        });
        const stuckCopies = copies.filter((copy) => !copy.reached.played);
        // What the copies that never played ran into, each copy once per
        // place and cause.
        const blockers = countBy(
            stuckCopies.flatMap((copy) => [...new Set(copy.failures.map((event) => (text(event.fields.origin) ?? "?") + "|" + (text(event.fields.cause) ?? "unknown")))].map((key) => ({ install: copy.install, key }))),
            (item) => item.key,
        ).map((row) => ({ origin: row.key.split("|")[0], cause: row.key.split("|")[1], copies: row.installs })).slice(0, 8);
        const journey = {
            copies: copies.length,
            steps: STEPS.map((key) => ({ key, copies: copies.filter((copy) => copy.reached[key]).length })),
            // Where the copies that never played stopped: the last step each reached.
            stuck: STEPS.slice(0, 4).map((key, index) => ({ key, copies: stuckCopies.filter((copy) => copy.furthest === index).length })),
            stuckCopies: stuckCopies.length,
            blockers,
            neverSignedIn: copies.filter((copy) => copy.signInFailed && !copy.reached.signedIn).length,
        };

        // MARK: Arrivals
        // The new copies, week by week, by how each was signed: those that
        // started on the device and the version picked, whatever game is.
        const arrivalsView = arrivals(phoneReports, data, filters);
        // What Check my installation found, on the device and the version picked.
        const checks = installChecks(named("check.done"), named("check.fix"));

        // MARK: Versions
        // Each version of Cartouche side by side, those it published first,
        // the newest first, whatever version is picked: how its copies fared
        // from opening to playing.
        const versionReports = phoneReports.filter((report) => !filters.device || report.device === filters.device);
        const versions = [...groupBy(versionReports, (report) => report.cartouche)]
            .map(([version, list]) => {
                const vEvents = list.filter((report) => report.kind === "event");
                const vSessions = list.filter((report) => report.kind === "session");
                const opens = vEvents.filter((event) => event.name === "app.opened");
                const ok = vEvents.filter((event) => event.name === "account.signedIn");
                const failedSignIns = vEvents.filter((event) => event.name === "error" && event.fields.origin === "signIn");
                const vErrors = vEvents.filter((event) => event.name === "error");
                const openedCopies = groupBy(opens, (event) => event.install);
                const errorKey = (event) => (text(event.fields.origin) ?? "?") + "|" + (text(event.fields.cause) ?? "unknown");
                const topError = countBy(vErrors, errorKey).sort((a, b) => b.installs - a.installs || b.count - a.count)[0];
                return {
                    version,
                    published: published(version),
                    copies: new Set(list.map((report) => report.install)).size,
                    opens: opens.length,
                    signIn: {
                        ok: ok.length,
                        failed: failedSignIns.length,
                        copies: new Set([...ok, ...failedSignIns].map((event) => event.install)).size,
                        okCopies: new Set(ok.map((event) => event.install)).size,
                    },
                    setUp: share([...openedCopies.values()], (own) => own.some((event) => event.fields.setUp === true)),
                    sessions: vSessions.length,
                    players: new Set(vSessions.filter(drewFrames).map((session) => session.install)).size,
                    bad: vSessions.filter((session) => BAD.has(endOf(session))).length,
                    errors: vErrors.length,
                    counted: vErrors.filter((event) => counted.has(event)).length,
                    errorCopies: new Set(vErrors.map((event) => event.install)).size,
                    // Its code too, which says more than a cause the app could not name.
                    topError: topError
                        ? {
                            origin: topError.key.split("|")[0],
                            cause: topError.key.split("|")[1],
                            error: mode(vErrors.filter((event) => errorKey(event) === topError.key).map((event) => text(event.fields.error))),
                            copies: topError.installs,
                            count: topError.count,
                        }
                        : null,
                    first: list.reduce((earliest, report) => (!earliest || report.day < earliest ? report.day : earliest), ""),
                    last: list.reduce((latest, report) => (report.day > latest ? report.day : latest), ""),
                };
            })
            .sort((a, b) => publishedFirst(a.version, b.version));

        // MARK: Compatibility
        // The games most played, on the models they were played on most: how
        // each ran there.
        const compatModels = countBy(sessions, (session) => session.device).slice(0, 8).map((row) => row.key);
        const compatibility = {
            models: compatModels,
            games: games.slice(0, 14).map((game) => {
                const list = sessions.filter((session) => gameId(session) === game.id);
                return { id: game.id, name: game.name, cover: game.cover, cells: compatModels.map((model) => verdict(list.filter((session) => session.device === model))) };
            }),
        };

        // MARK: Attention
        // What most needs a look, the widest first: the copies stuck at the
        // Apple sign-in, games that do not run or do not hold, nxnative commits
        // no Mac could build with, errors the newest version brought, crashes
        // several iPhones share, games at the edge of their memory.
        const attention = [];
        if (journey.neverSignedIn >= ATTENTION.signInCopies) {
            // The cause most of them met, of those an error says (since 0.11.1).
            const cause = countBy(
                copies.filter((copy) => copy.signInFailed && !copy.reached.signedIn)
                    .flatMap((copy) => [...new Set(copy.failures.filter((event) => event.fields.origin === "signIn").map((event) => text(event.fields.cause)).filter(Boolean))].map((key) => ({ install: copy.install, key }))),
                (item) => item.key,
            ).sort((a, b) => b.installs - a.installs)[0];
            attention.push({ key: "signIn", tone: "critical", copies: journey.neverSignedIn, cause: cause ? cause.key : null, causeCopies: cause ? cause.installs : 0, section: "parcours" });
        }
        const flagged = new Set();
        for (const game of games) {
            const judged = game.verdict;
            if ((judged.status === "none" || judged.status === "boots") && judged.iphones >= ATTENTION.gameIphones) {
                // Long sessions that counted no frame may be a game whose log
                // does not count them, as much as one stuck on a black screen.
                const uncounted = judged.status === "none" && judged.minutes >= UNCOUNTED_MINUTES;
                flagged.add(game.id);
                attention.push({
                    key: "game",
                    tone: judged.status === "none" && !uncounted ? "critical" : "serious",
                    copies: judged.iphones,
                    game: game.id,
                    name: game.name,
                    status: judged.status,
                    uncounted,
                    minutes: judged.minutes,
                    bad: judged.ends.bad,
                    sessions: judged.sessions,
                    ends: judged.ends,
                });
            }
        }
        // A commit nxnative broke: games that built fail with it on several
        // Macs, or no Mac builds anything with it. One Mac trying its games
        // again and again is not enough.
        for (const commit of builder.byCommit) {
            const broke = commit.regressedMacs >= ATTENTION.buildMacs;
            if (commit.commit && (broke || (!commit.built && commit.failedMacs >= ATTENTION.buildMacs))) {
                attention.push({ key: "build", tone: "serious", copies: broke ? commit.regressedMacs : commit.failedMacs, commit: commit.commit, failed: commit.failed, regressions: broke ? commit.regressions : 0, stage: commit.stage, last: commit.last, section: "builder" });
            }
        }
        for (const row of errorsView.byCode) {
            if (row.newIn && row.iphones >= ATTENTION.newErrorCopies) {
                attention.push({ key: "newError", tone: "warning", copies: row.iphones, version: row.newIn, origin: row.origin, cause: row.cause, stage: row.stage, count: row.count, section: "erreurs" });
            }
        }
        // The same address in the game's code on several iPhones is the same
        // bug; the aborts of a game on several iPhones, the game's, unless it
        // is there already for not running or not holding.
        for (const crash of endings.crashes) {
            if (crash.iphones < ATTENTION.crashIphones) continue;
            if (crash.where === "code") {
                attention.push({ key: "crash", tone: "serious", copies: crash.iphones, signal: crash.signal, pc: crash.pc, cause: crash.cause, count: crash.count, games: crash.games, section: "fins" });
            } else if (crash.game && !flagged.has(crash.game)) {
                // A game once, by its widest aborts.
                flagged.add(crash.game);
                attention.push({ key: "abort", tone: "serious", copies: crash.iphones, game: crash.game, name: gameOf(catalog, crash.game).name, signal: crash.signal, cause: crash.cause, count: crash.count, sessions: crash.of });
            }
        }
        for (const game of memory.byGame) {
            if (game.ratio >= ATTENTION.memoryShare) {
                attention.push({ key: "memory", tone: "warning", copies: games.find((item) => item.id === game.id)?.iphones ?? 1, game: game.id, name: game.name, peak: game.peak, limit: game.limit, ratio: game.ratio });
            }
        }
        // Copies whose renewals of their own fail, with no signature renewed
        // since: in a few days, their games no longer start.
        if (renewalsView.stuck >= ATTENTION.renewalCopies) {
            attention.push({ key: "renewal", tone: "serious", copies: renewalsView.stuck, cause: renewalsView.stuckCause ? renewalsView.stuckCause.key : null, causeCopies: renewalsView.stuckCause ? renewalsView.stuckCause.installs : 0, section: "renouvellements" });
        }
        // Builds of Cartouche Cloud that fail the same way, at the same step.
        for (const why of cloud.why) {
            if (why.count >= ATTENTION.cloudBuilds) {
                attention.push({ key: "cloud", tone: "serious", copies: why.count, step: why.step, stage: why.stage, cause: why.cause, games: why.games, commit: why.commit, last: why.last, section: "cloud" });
            }
        }
        const TONE_ORDER = { critical: 0, serious: 1, warning: 2 };
        attention.sort((a, b) => TONE_ORDER[a.tone] - TONE_ORDER[b.tone] || b.copies - a.copies);

        return {
            days,
            filters,
            options,
            totals: {
                iphones: new Set(reports.map((report) => report.install)).size,
                players: new Set(sessions.filter(drewFrames).map((session) => session.install)).size,
                sessions: sessions.length,
                minutes: sum(sessions.map((session) => session.minutes)),
                cadence: median(sessions.map(cadence)),
                bad: sessions.length ? endsOf(sessions).bad / sessions.length : null,
                errors: errors.length,
                counted: errors.filter((event) => counted.has(event)).length,
                errorIphones: new Set(errors.map((event) => event.install)).size,
                opens: named("app.opened").length,
                errorsPer100: named("app.opened").length ? (errors.filter((event) => counted.has(event)).length / named("app.opened").length) * 100 : null,
                // The copies that tried the Apple sign-in, and those it let through.
                signIn: (() => {
                    const tried = new Set([...signedIn, ...signInErrors].map((event) => event.install));
                    const through = new Set(signedIn.map((event) => event.install));
                    return tried.size ? { copies: tried.size, through: through.size, share: through.size / tried.size } : null;
                })(),
                builds: built.length + failed.length ? { built: built.length, failed: failed.length, share: built.length / (built.length + failed.length) } : null,
                macs: macs.length,
                // The copies that renewed by themselves, of those that tried.
                renewals: renewalsView.tried ? { copies: renewalsView.tried, through: renewalsView.through, share: renewalsView.through / renewalsView.tried } : null,
                cloud: cloud.built + cloud.failed ? { built: cloud.built, failed: cloud.failed, share: cloud.built / (cloud.built + cloud.failed) } : null,
                reports: reports.length + macEvents.length + macSessions.length + cloudEvents.length,
            },
            daily,
            journey,
            arrivals: arrivalsView,
            checks,
            versions,
            // The versions the window heard from that Cartouche never published.
            unpublished: [...new Set(phoneReports.map((report) => report.cartouche).filter((version) => version && !published(version)))].sort(newestFirst),
            compatibility,
            attention: attention.slice(0, ATTENTION.items),
            attentionMore: Math.max(0, attention.length - ATTENTION.items),
            // The rest, which the page shows when asked.
            attentionRest: attention.slice(ATTENTION.items),
            games,
            // How many games have each status, those measured on at least
            // three iPhones apart, as the game sheets ask.
            gameStatuses: STATUSES.map((status) => {
                const alike = games.filter((game) => game.verdict.status === status);
                return { status, games: alike.length, measured: alike.filter((game) => game.verdict.iphones >= 3).length };
            }),
            fluidity,
            heat,
            memory,
            endings,
            devices,
            installs,
            renewals: renewalsView,
            storage,
            cloud,
            errors: errorsView,
            builder,
            macGames,
            macPlay,
            eventNames,
            problems: data.problems ?? null,
            server: {
                count: data.count ?? 0,
                truncated: !!data.truncated,
                received: data.received ?? null,
                bytes: num(data.database?.bytes),
                rowsRead: num(data.database?.rowsRead),
                generated: data.generated ?? null,
            },
        };
    }

    root.CartoucheModel.build = build;
})(typeof window !== "undefined" ? window : globalThis);
