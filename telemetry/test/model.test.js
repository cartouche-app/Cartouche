// Tests of what the telemetry dashboard's page sums up (its model:
// dashboard/model.page.js, summary.page.js and sample.page.js), on the
// reports Cartouche makes (app-reports.json) as the telemetry server keeps
// them, on reports made for each case, and on the page's sample data.
//
//     node --import ./telemetry/test/text-modules.mjs --test telemetry/test/model.test.js

import assert from "node:assert/strict";
import { test } from "node:test";

import { REPORT, SESSION } from "../dashboard/worker.js";
import { APP_REPORTS, BUILDER_REPORTS, CATALOG, M, NOW, TODAY, answer, asRow, eventOf, sessionOf } from "./page.mjs";

test("the page shows every field of a session the Worker sends, in its order", () => {
  assert.deepEqual([...M.SHOWN], SESSION);
  const sample = M.demo(7, {}, NOW);
  assert.deepEqual([...sample.columns.report], REPORT);
});

test("the page sums up the reports Cartouche makes", () => {
  const model = M.build(answer(APP_REPORTS.map(asRow).reverse()), CATALOG);
  const [session] = APP_REPORTS;
  assert.equal(model.totals.iphones, 1);
  assert.equal(model.totals.sessions, 1);
  assert.equal(model.totals.minutes, session.minutes);
  assert.equal(model.totals.cadence, session.fps.median / session.targetFps);
  assert.equal(model.games.length, 1);
  const [game] = model.games;
  assert.equal(game.id, "0400C3F00006E000");
  assert.equal(game.name, "Mario Kart World");
  assert.equal(game.cover, "co9abc");
  assert.equal(game.fps, session.fps.median);
  // The slowest 5% only from the reading of the log that takes pauses out.
  assert.equal(game.low5, session.reader >= M.SLOWEST_READER ? session.fps.low5 : null);
  assert.equal(game.peak, session.memory.peakMiB);
  assert.deepEqual(game.tightest, { peak: session.memory.peakMiB, limit: session.memoryLimitMiB, ratio: session.memory.peakMiB / session.memoryLimitMiB });
  assert.deepEqual(model.memory.byGame.map((item) => [item.id, item.peak, item.limit]), [["0400C3F00006E000", session.memory.peakMiB, session.memoryLimitMiB]]);
  assert.equal(game.build, session.nxnative);
  assert.equal(game.ends.crash, 1);
  assert.deepEqual(model.endings.crashes.map((crash) => [crash.signal, crash.pc, crash.lr, crash.cause, crash.count]), [[6, "__pthread_kill+0x8", "pthread_kill+0x10c", "gpuLost", 1]]);
  assert.deepEqual(model.endings.gpuLost, { count: 1, read: 1 });
  assert.deepEqual(model.fluidity.frameMs.map((item) => item.value), [session.frameMs.p50, session.frameMs.p95, session.frameMs.p99]);
  assert.deepEqual(model.fluidity.settings.map((item) => item.key), ["DM_OPMODE=0", "DM_RENDER_SCALE=1.0"]);
  assert.equal(model.fluidity.upscaler[0].key, "metalfx");
  assert.deepEqual(model.fluidity.fold, { share: 1, yes: 1, known: 1 });
  assert.deepEqual(model.heat.minutes.map((item) => item.minutes), [18, 9, 8.2, 0]);
  assert.equal(model.heat.watts, session.cpu.watts);
  assert.equal(model.memory.headroom, session.memory.lowestHeadroomMiB);
  assert.deepEqual(model.memory.increased, { share: 1, yes: 1, known: 1 });
  assert.equal(model.installs.count, 1);
  // Where it came from, and how the Mac was reached.
  assert.deepEqual(model.installs.from.map((item) => [item.key, item.count]), [["mac", 1]]);
  assert.deepEqual(model.devices.models.map((item) => item.key), ["iPhone19,4"]);
  assert.deepEqual(model.devices.languages.map((item) => item.key), ["fr"]);
  assert.deepEqual(model.devices.deviceLanguages.map((item) => item.key), ["fr"]);
  assert.deepEqual(model.eventNames.map((item) => item.key), ["game.installed"]);
  const day = model.daily.find((item) => item.day === TODAY);
  assert.deepEqual([day.iphones, day.sessions, day.bad], [1, 1, 1]);
  assert.equal(day.cadence, session.fps.median / session.targetFps);
});

test("a session sent again counts once, at its highest seq; a variant counts for its game", () => {
  const [session] = APP_REPORTS;
  const again = { ...session, seq: session.seq + 5, minutes: 50, game: "0400C3F00006F000" };
  const model = M.build(answer([asRow(again), asRow(session)]), CATALOG);
  assert.equal(model.totals.sessions, 1);
  assert.equal(model.totals.minutes, 50);
  assert.equal(model.games[0].id, "0400C3F00006E000");
});

test("a Switch 2 game says so when a Switch game has the same name, and each counts apart", () => {
  const [first, second] = ["0100F7E00C70E000", "04009570209F8000"];
  const catalog = { ...CATALOG, games: { ...CATALOG.games, [first]: ["Hogwarts Legacy", "co1"], [second]: ["Hogwarts Legacy", null] } };
  const names = [first, second, "0400C3F00006E000"].map((id) => M.gameOf(catalog, id).name);
  // A Switch 2 game whose name is its own has nothing to add.
  assert.deepEqual(names, ["Hogwarts Legacy", "Hogwarts Legacy (Switch\u00a02)", "Mario Kart World"]);
  const model = M.build(answer([first, first, second].map((game, index) => asRow(sessionOf(index + 1, { game, gameVersion: "1.0.5" })))), catalog);
  assert.deepEqual(model.options.games.map((game) => [game.label, game.count]), [["Hogwarts Legacy", 2], ["Hogwarts Legacy (Switch\u00a02)", 1]]);
  assert.deepEqual(model.fluidity.gameVersions.map((row) => [row.key, row.count]), [["Hogwarts Legacy 1.0.5", 2], ["Hogwarts Legacy (Switch\u00a02) 1.0.5", 1]]);
});

test("Cartouche Builder's Macs are not iPhones", () => {
  const mac = { schema: 1, kind: "event", seq: 1, install: "0b1e2c3d-0000-4000-8000-000000000000", cartouche: "0.2.1", device: "Mac16,12", ios: "26.6", name: "builder.built", game: "0100000000010000", fields: { seconds: 3600, ipaMB: 2100, source: "dump", reasons: "named,shared" } };
  const model = M.build(answer([asRow(mac), ...APP_REPORTS.map(asRow)]), CATALOG);
  assert.equal(model.totals.iphones, 1);
  assert.equal(model.totals.macs, 1);
  assert.equal(model.builder.built.count, 1);
  assert.deepEqual(model.builder.built.reasons.map((item) => item.key), ["named", "shared"]);
  assert.equal(model.builder.built.games[0].name, "Super Mario Odyssey");
  assert.ok(!model.eventNames.some((item) => item.key.startsWith("builder.")));
});

test("the games played on a Mac are set apart from the iPhones', each Mac once", () => {
  // As Cartouche's console reads them in the log of nxnative's app for the Mac.
  const played = BUILDER_REPORTS.find((report) => report.kind === "session");
  const grown = { ...played, seq: played.seq + 3, minutes: 45 };
  const other = { ...played, install: "0b1e2c3d-0000-4000-8000-000000000000", session: "0f0f0f0f-0000-4000-8000-000000000001", device: "Mac15,9", minutes: 12, end: { kind: "crash", cause: "gpuLost" } };
  const opened = { schema: 1, kind: "event", seq: 1, install: played.install, cartouche: "0.2.1", device: "Mac16,12", ios: "26.6", name: "builder.opened", fields: { games: 3 } };
  const model = M.build(answer([asRow(grown), asRow(other), asRow(played), asRow(opened), ...APP_REPORTS.map(asRow)]), CATALOG);
  // Not an iPhone's: the iPhones' sections, filters and sums leave them out.
  assert.equal(model.totals.iphones, 1);
  assert.ok(model.games.every((game) => game.id !== played.game));
  assert.ok(model.options.games.every((item) => item.value !== played.game));
  assert.ok(model.options.devices.every((item) => !item.value.startsWith("Mac")));
  assert.equal(model.totals.sessions, APP_REPORTS.filter((report) => report.kind === "session").length);
  // Apart: the session read again once its log grew counts once, at its highest seq.
  assert.deepEqual(model.macPlay, { sessions: 2, macs: 2, minutes: 57 });
  const [game] = model.macGames;
  assert.equal(game.id, played.game);
  assert.equal(game.macs, 2);
  assert.equal(game.sessions, 2);
  assert.equal(game.minutes, 57);
  assert.equal(game.ends.ok, 1);
  assert.equal(game.ends.crash, 1);
  assert.equal(game.gpuLost, 1);
  assert.equal(game.fps, played.fps.median);
  assert.equal(game.target, 60);
  assert.deepEqual([...game.models].sort(), ["Mac15,9", "Mac16,12"]);
  assert.equal(game.build, played.nxnative);
  assert.equal(game.verdict.status, "boots", "one of two ended badly");
  assert.equal(model.totals.reports, APP_REPORTS.length + 1 + 2);
  // A game picked filters them too.
  assert.equal(M.build(answer([asRow(played), ...APP_REPORTS.map(asRow)]), CATALOG, { game: "0400C3F00006E000" }).macGames.length, 0);
});

test("the filters scope everything to a game, a model or a version", () => {
  const [session, event] = APP_REPORTS;
  const other = { ...session, session: "0f0f0f0f-0000-4000-8000-000000000000", install: "11111111-2222-4333-8444-555555555555", device: "iPhone18,1", game: "0100000000010000", minutes: 10, end: undefined };
  const rows = answer([asRow(other), asRow(session), asRow(event)]);
  const all = M.build(rows, CATALOG);
  assert.equal(all.totals.iphones, 2);
  assert.deepEqual(all.options.games.map((item) => item.value).sort(), ["0100000000010000", "0400C3F00006E000"]);
  const odyssey = M.build(rows, CATALOG, { game: "0100000000010000" });
  assert.equal(odyssey.totals.sessions, 1);
  assert.equal(odyssey.totals.iphones, 1);
  assert.equal(odyssey.installs.count, 0, "the other iPhone's install is of another game");
  assert.equal(odyssey.endings.ends.ok, 1);
  const model = M.build(rows, CATALOG, { device: "iPhone19,4" });
  assert.deepEqual(model.games.map((game) => game.id), ["0400C3F00006E000"]);
  assert.equal(M.build(rows, CATALOG, { version: "0.9.0" }).totals.reports, 0);
});

test("a game's memory is read against the limit of the iPhone it ran on", () => {
  const [session] = APP_REPORTS;
  const roomy = { ...session, memory: { ...session.memory, peakMiB: 5000 } };
  // In Cartouche's place: its limit is the iPhone's.
  const tight = { ...session, session: "0f0f0f0f-0000-4000-8000-000000000000", install: "11111111-2222-4333-8444-555555555555", memoryLimitMiB: 3376, increasedMemoryLimit: false, memory: { ...session.memory, peakMiB: 3000 }, process: undefined };
  const model = M.build(answer([asRow(roomy), asRow(tight)]), CATALOG);
  const [game] = model.games;
  assert.equal(game.peak, 5000);
  assert.deepEqual(game.tightest, { peak: 3000, limit: 3376, ratio: 3000 / 3376 });
  assert.deepEqual(model.memory.limits.map((item) => [item.key, item.count]), [[3376, 1], [6143, 1]]);
});

test("a game that ran behind the console is read against its process's limit, and one the player quit ended well", () => {
  const [session] = APP_REPORTS;
  const behind = { ...session, process: { ...session.process, limitMiB: 5120, quit: true }, end: { kind: "quit" } };
  const model = M.build(answer([asRow(behind)]), CATALOG);
  const [game] = model.games;
  assert.deepEqual(game.tightest, { peak: session.memory.peakMiB, limit: 5120, ratio: session.memory.peakMiB / 5120 });
  assert.equal(game.ends.ok, 1);
  assert.equal(game.ends.bad, 0);
});

test("a limit below the game's peak was not its own, and is not the one it came closest to", () => {
  const [session] = APP_REPORTS;
  // In 0.12, a game behind the console sent Cartouche's limit, below the game's own peak.
  const behind = { ...session, process: { ...session.process, limitMiB: 3376 } };
  const own = { ...session, session: "0f0f0f0f-0000-4000-8000-000000000000", memory: { ...session.memory, peakMiB: 5000 }, process: undefined };
  const [game] = M.build(answer([asRow(behind), asRow(own)]), CATALOG).games;
  assert.equal(game.peak, 5000);
  assert.deepEqual(game.tightest, { peak: 5000, limit: 6143, ratio: 5000 / 6143 });
  // Past every limit it sent, a game came close to none.
  assert.equal(M.build(answer([asRow(behind)]), CATALOG).games[0].tightest, null);
});

test("errors by version of Cartouche, against its openings, the newest version first", () => {
  const [, event] = APP_REPORTS;
  const opened = (cartouche, seq) => ({ ...event, cartouche, seq, name: "app.opened", game: undefined, fields: { games: 2 } });
  const error = (cartouche, seq) => ({ ...event, cartouche, seq, name: "error", game: undefined, fields: { origin: "storage", error: "NSPOSIXErrorDomain 60", background: true } });
  const rows = [opened("0.9.0", 1), error("0.9.0", 2), opened("0.10.0", 3), opened("0.10.0", 4), error("0.10.0", 5)].map(asRow);
  const model = M.build(answer(rows), CATALOG);
  assert.deepEqual(model.errors.byVersion, [{ version: "0.10.0", published: true, errors: 1, counted: 1, opens: 2 }, { version: "0.9.0", published: true, errors: 1, counted: 1, opens: 1 }]);
  assert.deepEqual(model.errors.byCode.map((row) => [row.origin, row.error, row.count]), [["storage", "NSPOSIXErrorDomain 60", 2]]);
  assert.deepEqual(["0.9.0", "0.10.0", "0.10.1", "1.0"].sort(M.newestFirst), ["1.0", "0.10.1", "0.10.0", "0.9.0"]);
});

test("a copy that meets the same error again before it opens the app once more counts it once in the rates", () => {
  // As in 0.16.2, on 26 November: a player taps Sign In again and again,
  // and it fails at once each time, LocalDevVPN not reaching the iPhone.
  const [, event] = APP_REPORTS;
  const stuck = { ...event, install: "5e7d1a2b-0000-4000-8000-000000000000", cartouche: "0.16.2", game: undefined };
  const other = { ...event, install: "9a4c3f10-0000-4000-8000-000000000000", cartouche: "0.16.2", game: undefined };
  let seq = 0;
  const opened = (copy) => ({ ...copy, seq: ++seq, name: "app.opened", fields: { games: 0 } });
  const vpn = (copy) => ({ ...copy, seq: ++seq, name: "error", fields: { origin: "signIn", cause: "vpn", stage: "deviceCheck", kind: "invalidVPN", error: "SideStore.OperationError 10", vpn: true, seconds: 0 } });
  const wifi = (copy) => ({ ...copy, seq: ++seq, name: "error", fields: { origin: "signIn", cause: "device", stage: "deviceCheck", kind: "noConnection", error: "SideStore.OperationError 17", vpn: true, seconds: 0 } });
  const reports = [
    // The stuck copy: 40 times the same error, then another, then, opened again, 20 times the first.
    opened(stuck), ...Array.from({ length: 40 }, () => vpn(stuck)), wifi(stuck), vpn(stuck),
    opened(stuck), ...Array.from({ length: 20 }, () => vpn(stuck)),
    // Another copy, which meets it once.
    opened(other), vpn(other), opened(other),
  ];
  // The server keeps them in any order: the copy's own order is its seq.
  const model = M.build(answer(reports.map(asRow).reverse()), CATALOG);
  // 62 + 1 errors sent; counted: the stuck copy's two errors of its first
  // opening, its one of its second, and the other copy's.
  assert.equal(model.totals.errors, 63);
  assert.equal(model.totals.counted, 4);
  assert.equal(model.totals.opens, 4);
  assert.equal(model.totals.errorsPer100, 100);
  assert.deepEqual(model.errors.byVersion, [{ version: "0.16.2", published: true, errors: 63, counted: 4, opens: 4 }]);
  const [version] = model.versions;
  assert.equal(version.errors, 63);
  assert.equal(version.counted, 4);
  assert.equal(model.daily.find((day) => day.day === TODAY).errorsPer100, 100);
  // What the errors are stays told as many times as they were sent.
  assert.deepEqual(model.errors.byCode.map((row) => [row.cause, row.count, row.iphones]), [["vpn", 62, 2], ["device", 1, 1]]);
});

test("the Apple sign-in says how often it goes through, the step it stops at and why", () => {
  const [, event] = APP_REPORTS;
  const failed = (seq, stage, cause, vpn) => ({ ...event, seq, name: "error", game: undefined, fields: { origin: "signIn", error: "SideStore 1", cause, stage, kind: "noDevice", vpn, pairing: true, seconds: 20 } });
  const signedIn = (seq) => ({ ...event, seq, name: "account.signedIn", game: undefined, fields: { seconds: 12, automatic: false } });
  const rows = [failed(1, "device", "device", false), failed(2, "device", "device", false), failed(3, "team", "appleServer", true), signedIn(4)].map(asRow);
  const model = M.build(answer(rows), CATALOG);
  const signIn = model.errors.signIn;
  assert.deepEqual([signIn.succeeded, signIn.failed, signIn.iphones], [1, 3, 1]);
  assert.deepEqual(signIn.byStage.map((row) => [row.key, row.count]), [["device", 2], ["team", 1]]);
  assert.deepEqual(model.errors.byCause.map((row) => [row.key, row.count]), [["device", 2], ["appleServer", 1]]);
  assert.deepEqual(signIn.vpn, { share: 1 / 3, yes: 1, known: 3 });
  assert.deepEqual([signIn.seconds, signIn.secondsOk], [20, 12]);
  assert.deepEqual(model.errors.byCode.map((row) => [row.cause, row.stage, row.kind, row.count]), [["device", "device", "noDevice", 2], ["appleServer", "team", "noDevice", 1]]);
  // An error from before the causes says none.
  const older = M.build(answer([asRow({ ...event, seq: 9, name: "error", game: undefined, fields: { origin: "storage", error: "NSPOSIXErrorDomain 60" } })]), CATALOG);
  assert.deepEqual(older.errors.byCause.map((row) => row.key), ["unknown"]);
});

// MARK: What the page makes of the reports

function onDay(day, report) {
  const row = asRow(report);
  row[REPORT.indexOf("day")] = day;
  return row;
}
const build = (reports) => M.build(answer(reports.map((report) => (Array.isArray(report) ? report : asRow(report)))), CATALOG);

test("the slowest 5% counts only from the reading of the log that takes pauses out", () => {
  assert.equal(M.SLOWEST_READER, 2);
  // Read before, a pause took this session's slowest 5% down to 12 frames a second.
  const before = sessionOf(1, { reader: 1, fps: { median: 59.9, low5: 12 } });
  const after = sessionOf(2, { reader: 2, fps: { median: 59.9, low5: 50 } });
  const model = build([before, after]);
  const [game] = model.games;
  assert.equal(game.low5, 50);
  assert.equal(game.low5Waiting, 1);
  assert.deepEqual([model.fluidity.low5, model.fluidity.low5Measured, model.fluidity.low5Waiting], [50, 1, 1]);
  assert.equal(game.verdict.status, "playable", "the pause makes no game « with issues »");
  const older = build([before]);
  assert.equal(older.games[0].low5, null);
  assert.equal(older.fluidity.low5, null);
  assert.equal(older.games[0].verdict.status, "playable");
});

test("the Duo's fold counts only from the reading of the log that ties it to the fold", () => {
  assert.equal(M.FOLD_READER, 3);
  // Read before, any iPhone upright said its picture and its controls were apart.
  const before = sessionOf(1, { reader: 2, display: { tv: false, foldSplit: true } });
  const upright = sessionOf(2, { reader: 3, display: { tv: false, foldSplit: false } });
  const unfolded = sessionOf(3, { reader: 3, display: { tv: false, foldSplit: true } });
  assert.deepEqual(build([before, upright, unfolded]).fluidity.fold, { share: 0.5, yes: 1, known: 2 });
  assert.equal(build([before]).fluidity.fold, null);
});

test("the sessions whose game saved a picture to its album count from the reading of the log that counts them", () => {
  assert.equal(M.ALBUM_READER, 8);
  const saved = sessionOf(1, { reader: 8, album: { saved: 3, failed: 1 } });
  const none = sessionOf(2, { reader: 8, album: undefined });
  const notSaved = sessionOf(3, { reader: 8, album: { saved: 0, failed: 2 } });
  // Read before, a session said no picture, whatever the game saved.
  const before = sessionOf(4, { reader: 7, album: undefined });
  const model = build([saved, none, notSaved, before]);
  assert.deepEqual(model.fluidity.album, { share: 1 / 3, yes: 1, known: 3 });
  assert.equal(model.fluidity.albumFailed, 3);
  assert.equal(build([before]).fluidity.album, null);
});

test("a lost GPU is a crash of its own, counted from the reading of the log that tells it", () => {
  assert.equal(M.GPU_LOST_READER, 4);
  const abort = { kind: "crash", signal: 6, pc: "__pthread_kill+0x8", lr: "pthread_kill+0x10c" };
  const lost = sessionOf(1, { reader: 4, end: { ...abort, cause: "gpuLost" } });
  // A Mac quits the game itself: no signal.
  const onMac = sessionOf(2, { reader: 4, end: { kind: "crash", cause: "gpuLost" } });
  const other = sessionOf(3, { reader: 4, end: abort });
  // Read before, a lost GPU was an abort like this one.
  const before = sessionOf(4, { reader: 3, end: abort });
  const model = build([lost, onMac, other, before]);
  assert.equal(model.endings.ends.crash, 4);
  assert.deepEqual(model.endings.gpuLost, { count: 2, read: 3 });
  assert.deepEqual(
    model.endings.crashes.map((crash) => [crash.signal, crash.cause, crash.count]).sort((a, b) => String(a).localeCompare(String(b))),
    [[6, "gpuLost", 1], [6, null, 2], [null, "gpuLost", 1]].sort((a, b) => String(a).localeCompare(String(b))),
  );
  assert.deepEqual(build([before]).endings.gpuLost, { count: 0, read: 0 });
});

test("a crash in the game's code goes by its address; an abort, whose address is the system's, by its game", () => {
  assert.ok(["main+0x8903c8", "sdk+0x2c10", "subsdk1+0x10", "rtld+0x4"].every((pc) => M.GAME_CODE.test(pc)));
  assert.ok(!["__pthread_kill+0x8", "objc_exception_throw+0x3c"].some((pc) => M.GAME_CODE.test(pc)));
  const smo = "0100000000010000";
  const segv = { kind: "crash", signal: 11, pc: "main+0x8903c8", lr: "main+0x8903bc" };
  const abort = { kind: "crash", signal: 6, pc: "__pthread_kill+0x8", lr: "pthread_kill+0x10c" };
  const { crashes } = build([
    // The same address in the game's code, in two games on two iPhones: one bug.
    sessionOf(1, { end: segv }),
    sessionOf(2, { game: smo, end: segv }),
    // Every abort stops in pthread_kill, whatever it was for: each game's apart, beside its sessions.
    sessionOf(3, { end: abort }),
    sessionOf(4, { game: smo, end: abort }),
    sessionOf(5, { game: smo, end: abort }),
    sessionOf(6, { game: smo }),
  ]).endings;
  assert.deepEqual(crashes.map((crash) => [crash.where, crash.signal, crash.pc, crash.game, crash.count, crash.iphones, crash.of]), [
    ["code", 11, "main+0x8903c8", null, 2, 2, null],
    ["system", 6, "__pthread_kill+0x8", smo, 2, 2, 4],
    ["system", 6, "__pthread_kill+0x8", "0400C3F00006E000", 1, 1, 2],
  ]);
  assert.deepEqual(crashes[0].games, ["0400C3F00006E000", smo]);
});

test("a game's verdict follows the game sheets' rules, each iPhone counting once", () => {
  const status = (sessions) => {
    const { verdict } = build(sessions).games[0];
    return [verdict.status, verdict.reasons.map((reason) => reason.key)];
  };
  const good = (n, fields = {}) => sessionOf(n, { fps: { median: 59.5, low5: 50 }, reader: 2, ...fields });
  assert.deepEqual(status([good(1), good(2), good(3)]), ["playable", []]);
  // One iPhone that played five slow sessions weighs as much as each of the two others.
  const slow = Array.from({ length: 5 }, () => good(1, { fps: { median: 20, low5: 15 } }));
  assert.deepEqual(status([...slow, good(2), good(3)]), ["playable", []]);
  const verdict = build([...slow, good(2), good(3)]).games[0].verdict;
  assert.deepEqual([verdict.iphones, verdict.sessions, verdict.fps, verdict.low], [3, 7, 59.5, 50]);
  // Below 90 % of the rate the game asks for, or its slowest 5 % below 75 %.
  assert.deepEqual(status([good(1, { fps: { median: 50, low5: 48 } }), good(2, { fps: { median: 52, low5: 48 } })]), ["issues", ["fps"]]);
  assert.deepEqual(status([good(1, { fps: { median: 59, low5: 40 } }), good(2, { fps: { median: 59, low5: 42 } })]), ["issues", ["slowest"]]);
  // One session in ten that ends badly; half of them.
  const crashed = (n) => good(n, { end: { kind: "crash", signal: 11, pc: "main+0x10", lr: "main+0x0" } });
  assert.deepEqual(status([crashed(1), ...Array.from({ length: 9 }, (_, index) => good(2 + index))]), ["issues", ["bad"]]);
  assert.deepEqual(status([crashed(1), crashed(2), good(3), good(4)]), ["boots", ["bad"]]);
  // No frame at all.
  const blank = (n) => sessionOf(n, { fps: undefined, frames: 0, end: { kind: "boot-failed" } });
  assert.deepEqual(status([blank(1), blank(2)]), ["none", ["noFrame"]]);
  assert.equal(M.verdict([]), null);
});

test("the games of each verdict, and those measured on three iPhones at least, as the game sheets ask", () => {
  const good = (n, fields = {}) => sessionOf(n, { fps: { median: 59.5, low5: 50 }, reader: 2, ...fields });
  const model = build([good(1), good(2), good(3), good(1, { game: "0400486024DEC000" }), sessionOf(4, { game: "0100000000010000", fps: undefined, frames: 0 })]);
  assert.deepEqual(model.gameStatuses, [
    { status: "playable", games: 2, measured: 1 },
    { status: "issues", games: 0, measured: 0 },
    { status: "boots", games: 0, measured: 0 },
    { status: "none", games: 1, measured: 0 },
  ]);
});

test("the players' journey: a step reached counts those before it, even unsaid", () => {
  const journey = build([
    // 1 opened Cartouche, no more; 2 opened it, and the Apple sign-in failed.
    eventOf(1, "app.opened", { setUp: false, signedIn: false }),
    eventOf(2, "app.opened", { setUp: false, signedIn: false }),
    eventOf(2, "error", { origin: "signIn", cause: "appleServer", stage: "account" }),
    // 3 went all the way, and played on two days.
    eventOf(3, "app.opened", { setUp: true, signedIn: true }),
    eventOf(3, "account.signedIn", { seconds: 12 }),
    eventOf(3, "game.installed", { version: "1.0.0" }, { game: "0400C3F00006E000" }),
    onDay("2026-11-09", sessionOf(3)),
    sessionOf(3),
    // 4 ran a version that said neither its sign-in nor its set-up, and played.
    eventOf(4, "game.installed", {}, { game: "0400C3F00006E000" }),
    sessionOf(4),
    // 5 was installed with the player's own certificate, by the Cartouche
    // Installer; 6 too, signed by a signing app on the iPhone.
    eventOf(5, "app.opened", { setUp: false, signedIn: false, signing: "imported" }),
    eventOf(6, "app.opened", { setUp: false, signedIn: false, signing: "iphone", iml: "leftOut", gameKeychains: "leftOut" }),
  ]).journey;
  assert.equal(journey.copies, 6);
  assert.deepEqual(journey.steps.map((step) => [step.key, step.copies]), [["opened", 6], ["signedIn", 4], ["setUp", 2], ["installed", 2], ["played", 2], ["returned", 1]]);
  assert.equal(journey.stuckCopies, 4);
  assert.deepEqual(journey.stuck.map((step) => [step.key, step.copies]), [["opened", 2], ["signedIn", 2], ["setUp", 0], ["installed", 0]]);
  assert.deepEqual(journey.blockers, [{ origin: "signIn", cause: "appleServer", copies: 1 }]);
  assert.equal(journey.neverSignedIn, 1);
});

test("the new copies, week by week: new from one of their first three reports, in the week of their first, by how each was signed", () => {
  const at = (day, report) => onDay(day, report);
  const opened = (n, seq, fields, extra = {}) => eventOf(n, "app.opened", fields, { seq, ...extra });
  const a = build([
    // 1 signed in with its Apple ID, got WireGuard's tunnel up after its
    // step, a game from Cartouche Cloud, and played on two days.
    at("2026-11-02", opened(1, 1, { signing: "account", certificate: "none", vpnApp: "wireGuard", vpn: false })),
    at("2026-11-02", eventOf(1, "offer.shown", { offer: "wireGuardGet", place: "guide" }, { seq: 2 })),
    at("2026-11-02", eventOf(1, "offer.tapped", { offer: "wireGuardGet", place: "guide" }, { seq: 3 })),
    at("2026-11-02", eventOf(1, "account.signedIn", { seconds: 20 }, { seq: 4 })),
    at("2026-11-02", eventOf(1, "offer.taken", { offer: "wireGuardGet", minutes: 4 }, { seq: 5 })),
    at("2026-11-02", eventOf(1, "game.installed", { from: "cloud" }, { seq: 6, game: "0400C3F00006E000" })),
    at("2026-11-02", sessionOf(1, { seq: 7 })),
    at("2026-11-04", sessionOf(1, { seq: 8 })),
    // 2, installed by the player's SideStore in 0.16.0, whose first report
    // was lost: no certificate, its tunnel down.
    at("2026-11-08", opened(2, 2, { signing: "sidestore.cartouche", certificate: "none", vpnApp: "localDevVPN", vpn: false })),
    at("2026-11-08", eventOf(2, "offer.tapped", { offer: "sideStorePairing", place: "guide" }, { seq: 3 })),
    // 3 started before the window.
    at("2026-11-02", opened(3, 4, { signing: "account", certificate: "works", vpn: true })),
    // 4, from the Cartouche Installer with the player's own certificate,
    // which did not go in; its tunnel is not its to say.
    at("2026-11-09", opened(4, 1, { signing: "imported", certificate: "none" })),
    at("2026-11-09", eventOf(4, "signing.imported", { via: "installer", outcome: "noOwnProfile" }, { seq: 2 })),
    // 5, signed on the iPhone, its certificate in and a game from its Mac,
    // on the window's first day, a Wednesday.
    at("2026-10-14", opened(5, 1, { signing: "iphone", certificate: "none" })),
    at("2026-10-14", eventOf(5, "signing.imported", { via: "setup", outcome: "imported" }, { seq: 2 })),
    at("2026-10-14", eventOf(5, "game.installed", { from: "mac", link: "cable" }, { seq: 3, game: "0400C3F00006E000" })),
    // 6 never got to a start that said how it was signed.
    at("2026-11-09", eventOf(6, "error", { origin: "signIn", cause: "appleServer", stage: "account" }, { seq: 1 })),
    // 7 played, the report of its game installed lost: a game played was
    // installed, with a certificate that works.
    at("2026-11-03", opened(7, 3, { signing: "account", certificate: "checking", vpnApp: "wireGuard", vpn: true })),
    at("2026-11-03", sessionOf(7, { seq: 4 })),
    // 8's tunnel was down as it started, up for the renewal it made itself;
    // 9's version said nothing of it.
    at("2026-11-09", opened(8, 1, { signing: "account", certificate: "works", vpnApp: "localDevVPN", vpn: false })),
    at("2026-11-09", eventOf(8, "renewal.done", { seconds: 30, automatic: true }, { seq: 2 })),
    at("2026-11-09", opened(9, 1, { signing: "account", certificate: "works" })),
  ]).arrivals;
  const steps = (tally) => (tally.few ? tally.copies : [tally.copies, ...M.ARRIVAL_STEPS.map((key) => (tally.steps[key] ? `${tally.steps[key].yes}/${tally.steps[key].known}` : null))]);
  assert.equal(a.copies, 8);
  assert.deepEqual(M.ARRIVAL_STEPS, ["certificate", "tunnel", "installed", "played", "returned"]);
  assert.deepEqual(steps(a.period.all), [8, "5/8", "3/4", "3/8", "2/8", "1/8"]);
  assert.deepEqual(M.ARRIVAL_MODES.map((mode) => steps(a.period.modes[mode])), [[4, "4/4", "3/3", "2/4", "2/4", "1/4"], 1, 1, 1, 1]);
  // The newest week first, which is not over; the first, which the window cuts.
  assert.deepEqual(a.weeks.map((week) => [week.week, week.end, week.running, week.cut, steps(week.all)]), [
    ["2026-11-09", "2026-11-15", true, false, [4, "2/4", "1/1", "0/4", "0/4", "0/4"]],
    ["2026-11-02", "2026-11-08", false, false, [3, "2/3", "2/3", "2/3", "2/3", "1/3"]],
    ["2026-10-12", "2026-10-18", false, true, 1],
  ]);
  // The first game of those that installed one: from Cartouche Cloud, the Mac, or unsaid.
  assert.equal(a.installed, 3);
  assert.deepEqual(a.paths.map((path) => [path.key, path.copies]), [["cloud", 1], ["mac", 1], ["ipa", 0], ["unsaid", 1]]);
  // Each step the app measures, its copies once; too few to say more under three.
  const wireGuard = a.measured.find((step) => step.key === "wireGuard");
  assert.deepEqual([wireGuard.shown, wireGuard.tapped, wireGuard.offer, wireGuard.taken, wireGuard.minutes, wireGuard.few],
    [1, [{ offer: "wireGuardGet", copies: 1 }, { offer: "wireGuardAdd", copies: 0, sent: [] }], "wireGuardGet", 1, 4, true]);
  const pairing = a.measured.find((step) => step.key === "sideStorePairing");
  assert.deepEqual([pairing.shown, pairing.tapped, pairing.taken, pairing.few], [null, [{ offer: "sideStorePairing", copies: 1 }], null, true]);
  const cloud = a.measured.find((step) => step.key === "cloudPage");
  assert.deepEqual([cloud.shown, cloud.taken, cloud.kinds, cloud.few], [0, 0, [], false]);
  // A copy is new from its third report, not its fourth.
  assert.equal(M.STARTED, 3);
  assert.equal(M.LEAST, 3);
});

test("the steps the app measures: where a share sheet sent, what a step asked once done, its minutes and its ways, and the first game of Cartouche Cloud on the copies linked", () => {
  const reports = [];
  const seqs = {};
  const event = (n, name, fields) => reports.push(onDay("2026-11-09", eventOf(n, name, fields, { seq: (seqs[n] = (seqs[n] ?? 0) + 1) })));
  // 1, 2 and 3 sign with their Apple ID through WireGuard, and were shown
  // WireGuard's step, the home's banner on its tunnel, the guide's step of a
  // Mac and of a games folder, and the page of Cartouche Cloud.
  for (const n of [1, 2, 3]) {
    event(n, "app.opened", { signing: "account", certificate: "works", vpnApp: "wireGuard", vpn: false });
    event(n, "offer.shown", { offer: "wireGuardGet", place: "guide" });
    event(n, "offer.tapped", { offer: "wireGuardAdd", place: "guide" });
    event(n, "offer.shown", { offer: "tunnelBanner", place: "home" });
    event(n, "offer.shown", { offer: "buildCloud", place: "guide" });
    event(n, "offer.tapped", { offer: "buildSend", place: "guide" });
    event(n, "offer.shown", { offer: "folderChoose", place: "guide" });
    event(n, "offer.shown", { offer: "cloudSignUp", place: "cloud" });
  }
  // Where the share sheet of Add Cartouche's tunnel sent it: to an app each
  // time, and to Files once more.
  for (const n of [1, 2, 3]) event(n, "offer.taken", { offer: "wireGuardAdd", kind: "app" });
  event(3, "offer.taken", { offer: "wireGuardAdd", kind: "files" });
  // The home's banner, tapped by 1 and 2; the tunnel worked after it on 1 and 3.
  event(1, "offer.tapped", { offer: "tunnelBanner", place: "home" });
  event(2, "offer.tapped", { offer: "tunnelBanner", place: "home" });
  event(1, "offer.taken", { offer: "tunnelBanner", minutes: 10 });
  event(3, "offer.taken", { offer: "tunnelBanner", minutes: 30 });
  // Send the steps to my Mac, by AirDrop twice and by a message once.
  event(1, "offer.taken", { offer: "buildSend", kind: "airDrop" });
  event(2, "offer.taken", { offer: "buildSend", kind: "airDrop" });
  event(3, "offer.taken", { offer: "buildSend", kind: "message" });
  // A games folder chosen after the guide's step, on SMB twice and in Files once.
  event(1, "offer.tapped", { offer: "folderChoose", place: "guide" });
  event(1, "offer.taken", { offer: "folderChoose", kind: "smb", minutes: 3 });
  event(2, "offer.taken", { offer: "folderChoose", kind: "folder", minutes: 5 });
  event(3, "offer.taken", { offer: "folderChoose", kind: "smb", minutes: 7 });
  // Each linked to Cartouche Cloud; 1's account built a game, 2's failed to,
  // and 3's has none.
  for (const n of [1, 2, 3]) event(n, "offer.taken", { offer: "cloudSignUp", kind: n === 3 ? "link" : "code" });
  event(1, "offer.taken", { offer: "buildCloud", kind: "sent" });
  event(1, "offer.taken", { offer: "buildCloud", kind: "built" });
  event(2, "offer.taken", { offer: "buildCloud", kind: "sent" });
  event(2, "offer.taken", { offer: "buildCloud", kind: "failed" });
  // 4 and 5, the IPA for an Apple ID a signing app signed without its app
  // group, went for the Cartouche Installer; 6, the IPA for its own
  // certificate installed without its profile, for the IPA to sign with it.
  for (const n of [4, 5]) {
    event(n, "app.opened", { signing: "account", certificate: "none", vpnApp: "wireGuard", vpn: false });
    event(n, "offer.shown", { offer: "ownCertificateIPA", place: "guide" });
    event(n, "offer.tapped", { offer: "installerFirst", place: "guide" });
  }
  event(6, "app.opened", { signing: "iphone", certificate: "none" });
  event(6, "offer.shown", { offer: "signWithProfile", place: "guide" });
  event(6, "offer.tapped", { offer: "signWithProfile", place: "guide" });
  const a = build(reports).arrivals;
  const step = (key) => a.measured.find((row) => row.key === key);
  assert.equal(a.copies, 6);
  assert.deepEqual(a.measured.map((row) => row.key),
    ["wireGuard", "tunnelBanner", "macStep", "gamesFolder", "cloudPage", "cloudGame", "signedElsewhere", "sideStorePairing", "sideStoreReinstall", "howToGetGame",
      "fileChosen"]);
  // Add Cartouche's tunnel, and where its share sheet sent it, each copy once for each.
  assert.deepEqual(step("wireGuard").tapped, [{ offer: "wireGuardGet", copies: 0 }, { offer: "wireGuardAdd", copies: 3, sent: [{ key: "app", copies: 3 }, { key: "files", copies: 1 }] }]);
  // The home's banner: the tunnel worked after it on two copies, in 20
  // minutes in the median, which says their tunnel came up.
  const banner = step("tunnelBanner");
  assert.deepEqual([banner.shown, banner.tapped, banner.offer, banner.taken, banner.minutes, banner.kinds, banner.few], [3, [{ offer: "tunnelBanner", copies: 2 }], "tunnelBanner", 2, 20, null, false]);
  assert.deepEqual(a.period.all.steps.tunnel, { share: 2 / 5, yes: 2, known: 5 });
  // The guide's step of a Mac, Send the steps to my Mac first, and where it sent them.
  assert.deepEqual(step("macStep").tapped, [
    { offer: "buildSend", copies: 3, sent: [{ key: "airDrop", copies: 2 }, { key: "message", copies: 1 }] },
    { offer: "buildCloud", copies: 0 },
    { offer: "buildHaveIPA", copies: 0 },
    { offer: "buildSkip", copies: 0 },
  ]);
  assert.equal(step("macStep").taken, null);
  // The guide's step of a games folder: one chosen on each copy, in 5 minutes in the median, on SMB twice.
  const folder = step("gamesFolder");
  assert.deepEqual([folder.shown, folder.tapped, folder.taken, folder.minutes, folder.kinds], [3, [{ offer: "folderChoose", copies: 1 }], 3, 5, [{ key: "smb", copies: 2 }, { key: "folder", copies: 1 }]]);
  // Cartouche Cloud's page, then the first game of the accounts linked,
  // counted on the copies linked, as each said how far it went.
  assert.deepEqual(step("cloudPage").kinds, [{ key: "code", copies: 2 }, { key: "link", copies: 1 }]);
  const cloudGame = step("cloudGame");
  assert.deepEqual([cloudGame.shown, cloudGame.tapped, cloudGame.offer, cloudGame.taken, cloudGame.minutes, cloudGame.kinds, cloudGame.few],
    [3, [], "buildCloud", 2, null, [{ key: "sent", copies: 2 }, { key: "built", copies: 1 }, { key: "failed", copies: 1 }], false]);
  // The first step of a copy a signing app signed: the Cartouche Installer
  // first, and the IPA to sign again with its profile.
  const elsewhere = step("signedElsewhere");
  assert.equal(elsewhere.shown, 3);
  assert.deepEqual(elsewhere.tapped.map((button) => button.offer), ["installerFirst", "importCertificate", "ownCertificateIPA", "signWithProfile", "noP12", "getInstaller"]);
  assert.deepEqual(elsewhere.tapped.filter((button) => button.copies).map((button) => [button.offer, button.copies]), [["installerFirst", 2], ["signWithProfile", 1]]);
});

test("a file chosen for a game that is no IPA: what it was, How to get a game in its message, a game installed since, and no error of Cartouche's", () => {
  const reports = [];
  const seqs = {};
  const event = (n, name, fields, extra = {}) => reports.push(onDay("2026-11-09", eventOf(n, name, fields, { seq: (seqs[n] = (seqs[n] ?? 0) + 1), ...extra })));
  const error = "LiveContainerSwiftUI.CartoucheInstallError 1";
  const chose = (n, kind) => event(n, "error", { origin: "install", cause: "notAnIPA", kind, error, background: false });
  const installed = (n, from) => event(n, "game.installed", { from }, { game: "0400C3F00006E000" });
  for (const n of [1, 2, 3, 4]) event(n, "app.opened", { signing: "account", certificate: "works" });
  // 1 chose its copy of a game twice, went to the guide from the message,
  // and installed the game its Mac built.
  chose(1, "gameCopy");
  chose(1, "gameCopy");
  event(1, "offer.tapped", { offer: "howToGetGame", place: "message" });
  installed(1, "mac");
  // 2 had a game already, and had tapped How to get a game on the home:
  // another file, then a ZIP that holds an IPA.
  event(2, "offer.tapped", { offer: "howToGetGame", place: "home" });
  installed(2, "file");
  chose(2, "notAnIPA");
  chose(2, "packedIPA");
  // 3 chose its copy of a game, and no more.
  chose(3, "gameCopy");
  // 4 tapped How to get a game on the home, and its IPA was damaged.
  event(4, "offer.tapped", { offer: "howToGetGame", place: "home" });
  event(4, "error", { origin: "install", cause: "fileUnreadable", kind: "damagedIPA", error, background: false });
  const model = build(reports);
  const step = (key) => model.arrivals.measured.find((row) => row.key === key);
  const chosen = step("fileChosen");
  assert.deepEqual([chosen.shown, chosen.files, chosen.tapped, chosen.offer, chosen.taken, chosen.few],
    [3, [{ key: "gameCopy", copies: 2 }, { key: "notAnIPA", copies: 1 }, { key: "packedIPA", copies: 1 }], [{ offer: "howToGetGame", copies: 1 }], null, 1, false]);
  // The home's button in its own row.
  assert.deepEqual(step("howToGetGame").tapped, [{ offer: "howToGetGame", copies: 2 }]);
  // The damaged IPA is the only error the page counts, in the period as in
  // the version's rate.
  assert.equal(model.errors.count, 1);
  assert.deepEqual(model.errors.byCode.map((row) => [row.cause, row.kind, row.iphones]), [["fileUnreadable", "damagedIPA", 1]]);
  assert.deepEqual(model.errors.byVersion.map((row) => [row.errors, row.counted]), [[1, 1]]);
  assert.deepEqual(model.versions.map((row) => [row.errors, row.counted, row.topError.cause]), [[1, 1, "fileUnreadable"]]);
  assert.equal(model.daily.reduce((all, day) => all + day.errors, 0), 1);
});

test("Check my installation: what each copy's first check found, what its last still did, and the buttons tapped under a link, on the model picked", () => {
  const check = (n, seq, fields, extra = {}) => eventOf(n, "check.done", fields, { seq, ...extra });
  const fix = (n, seq, link, what) => eventOf(n, "check.fix", { link, fix: what }, { seq });
  const linked = { signature: "certificateWorks", appGroup: "appGroupWorks", liveProcess: "liveProcessThere", pairing: "pairingThere", appleID: "signedIn" };
  const reports = [
    // 1's tunnel had never worked, and Increased Memory Limit came with an
    // install again: WireGuard set up from the page, twice, then the
    // tunnel worked; the memory is still to get.
    check(1, 10, { ...linked, tunnel: "tunnelNeverWorked", memory: "memoryReinstall", problems: 1, warnings: 1 }),
    fix(1, 11, "tunnel", "tunnel"),
    fix(1, 12, "tunnel", "tunnel"),
    check(1, 13, { ...linked, tunnel: "tunnelWorked", memory: "memoryReinstall", problems: 0, warnings: 1 }),
    // 2's tunnel had never worked either; it never checked again.
    check(2, 4, { ...linked, tunnel: "tunnelNeverWorked", memory: "memoryGranted", problems: 1, warnings: 0 }),
    // 3, signed without its app group, went for the Cartouche Installer,
    // and checked again from the same copy.
    check(3, 6, { signature: "certificateWorks", appGroup: "appGroupMissing", memory: "memoryGranted", problems: 1, warnings: 0 }),
    fix(3, 7, "appGroup", "getInstaller"),
    check(3, 8, { signature: "certificateWorks", appGroup: "appGroupMissing", memory: "memoryGranted", problems: 1, warnings: 0 }),
    // 4 had nothing to set right: no games folder chosen and the automation
    // of every night not made say only that nothing is to do yet.
    check(4, 20, { signature: "certificateWorks", gamesFolders: "noFolder", nightly: "nightlyToMake", freeSpace: "roomEnough", problems: 0, warnings: 0 }),
    // 5, on another model.
    check(5, 2, { ...linked, tunnel: "tunnelNeverWorked", problems: 1, warnings: 0 }, { device: "iPhone18,1" }),
  ];
  const checks = (filters = {}) => M.build(answer(reports.map(asRow)), CATALOG, filters).checks;
  const all = checks();
  assert.deepEqual([all.copies, all.few, all.troubled, all.again, all.mended], [5, false, 4, 2, 1]);
  // Each reason to set a link right, a problem or a warning; those that
  // say nothing is to do yet are none.
  assert.deepEqual(all.reasons, [
    { link: "tunnel", reason: "tunnelNeverWorked", problem: true, first: 3, last: 2 },
    { link: "appGroup", reason: "appGroupMissing", problem: true, first: 1, last: 1 },
    { link: "memory", reason: "memoryReinstall", problem: false, first: 1, last: 1 },
  ]);
  // Each copy once for each button, however often it tapped it.
  assert.deepEqual(all.fixes, [{ key: "tunnel", copies: 1 }, { key: "getInstaller", copies: 1 }]);
  // A model picked keeps the checks made on it.
  const picked = checks({ device: "iPhone18,1" });
  assert.deepEqual([picked.copies, picked.few, picked.troubled], [1, true, 1]);
  assert.deepEqual(M.CHECK_LINKS, ["signature", "appGroup", "liveProcess", "pairing", "appleID", "tunnel", "memory", "gamesFolders", "freeSpace", "updates", "nightly"]);
});

test("the new copies a filter keeps are those that started on its version or its device, with all they did after", () => {
  const started = (n, version, extra = {}) => eventOf(n, "app.opened", { signing: "account", certificate: "works", vpn: false }, { seq: 1, cartouche: version, ...extra });
  const reports = [
    // 1, 3 and 4 started with 0.23.0; 1 renewed itself in 0.24.0, its tunnel up.
    started(1, "0.23.0"),
    eventOf(1, "renewal.done", { seconds: 30, automatic: true }, { seq: 2, cartouche: "0.24.0" }),
    started(3, "0.23.0"),
    started(4, "0.23.0"),
    // 2 started with 0.24.0, on another model.
    started(2, "0.24.0", { device: "iPhone18,1" }),
  ].map(asRow);
  const arrivals = (filters) => M.build(answer(reports), CATALOG, filters).arrivals;
  assert.equal(arrivals({}).copies, 4);
  const first = arrivals({ version: "0.23.0" });
  assert.equal(first.copies, 3);
  assert.deepEqual(first.period.modes.account.steps.tunnel, { share: 1 / 3, yes: 1, known: 3 });
  assert.equal(arrivals({ version: "0.24.0" }).copies, 1);
  assert.equal(arrivals({ device: "iPhone18,1" }).copies, 1);
  // A week starts on a Monday, in UTC, across the years too.
  assert.deepEqual(["2026-11-02", "2026-11-08", "2026-11-09", "2027-01-01"].map(M.weekOf), ["2026-11-02", "2026-11-02", "2026-11-09", "2026-12-28"]);
});

test("each version says how far its copies got, the newest first", () => {
  const older = { cartouche: "0.11.1" };
  const newer = { cartouche: "0.11.2" };
  const model = build([
    eventOf(1, "app.opened", { setUp: false }, older),
    eventOf(1, "error", { origin: "signIn", cause: "appleServer", error: "SideSign.ServerError 1" }, older),
    eventOf(2, "app.opened", { setUp: true }, older),
    eventOf(2, "account.signedIn", {}, older),
    sessionOf(2, { ...older, end: { kind: "crash", signal: 11, pc: "main+0x10", lr: "main+0x0" } }),
    eventOf(3, "app.opened", { setUp: true }, newer),
    eventOf(3, "account.signedIn", {}, newer),
    sessionOf(3, newer),
  ]);
  assert.deepEqual(model.versions.map((row) => row.version), ["0.11.2", "0.11.1"]);
  const [two, one] = model.versions;
  assert.deepEqual(one.signIn, { ok: 1, failed: 1, copies: 2, okCopies: 1 });
  assert.deepEqual(one.setUp, { share: 0.5, yes: 1, known: 2 });
  assert.deepEqual([one.copies, one.opens, one.players, one.sessions, one.bad, one.errors], [2, 2, 1, 1, 1, 1]);
  assert.deepEqual(one.topError, { origin: "signIn", cause: "appleServer", error: "SideSign.ServerError 1", copies: 1, count: 1 });
  assert.deepEqual([two.copies, two.players, two.bad, two.errors, two.topError], [1, 1, 0, 0, null]);
  // A version picked leaves the others beside it.
  const picked = M.build(answer([eventOf(1, "app.opened", {}, older), eventOf(3, "app.opened", {}, newer)].map(asRow)), CATALOG, { version: "0.11.1" });
  assert.deepEqual(picked.versions.map((row) => row.version), ["0.11.2", "0.11.1"]);
});

test("a share says what it counts, and only its counts under twenty copies", () => {
  // French figures, as the page writes them, their spaces as plain ones:
  // ICU puts a no-break space before %, and a narrow one between thousands.
  const words = (found, digits) => M.shareWords(found, digits)?.replace(/[\u00a0\u202f]/g, " ") ?? null;
  assert.equal(M.FEW, 20);
  assert.equal(words(null), null);
  assert.equal(words({ share: 12 / 48, yes: 12, known: 48 }), "25 % (12 sur 48)");
  assert.equal(words({ share: 13 / 48, yes: 13, known: 48 }), "27 % (13 sur 48)");
  assert.equal(words({ share: 108 / 2000, yes: 108, known: 2000 }, 1), "5,4 % (108 sur 2 000)");
  assert.equal(words({ share: 5 / 20, yes: 5, known: 20 }), "25 % (5 sur 20)");
  assert.equal(words({ share: 3 / 19, yes: 3, known: 19 }), "3 sur 19");
  assert.equal(words({ share: 0, yes: 0, known: 1 }), "0 sur 1");
});

test("each game on each model, the most played first", () => {
  const model = build([
    sessionOf(1, { device: "iPhone19,4", reader: 2, fps: { median: 59.9, low5: 55 } }),
    sessionOf(2, { device: "iPhone19,4", reader: 2, fps: { median: 59.5, low5: 55 } }),
    sessionOf(3, { device: "iPhone15,4", fps: undefined, frames: 0, end: { kind: "boot-failed" } }),
    sessionOf(4, { device: "iPhone19,4", game: "0100000000010000", minutes: 5 }),
  ]);
  const { models, games } = model.compatibility;
  assert.deepEqual(models, ["iPhone19,4", "iPhone15,4"]);
  assert.deepEqual(games.map((game) => game.id), ["0400C3F00006E000", "0100000000010000"]);
  assert.deepEqual(games[0].cells.map((cell) => cell && [cell.status, cell.iphones]), [["playable", 2], ["none", 1]]);
  assert.deepEqual(games[1].cells.map((cell) => cell && cell.status), ["playable", null]);
});

test("the settings that change from one session to another come apart from those all share", () => {
  const fluidity = build([
    sessionOf(1, { settings: { DM_OPMODE: "0", DM_RENDER_SCALE: "1.0", DM_LANG: "fr" } }),
    sessionOf(2, { settings: { DM_OPMODE: "1", DM_RENDER_SCALE: "1.0" } }),
  ]).fluidity;
  assert.deepEqual(fluidity.variedSettings.map((item) => [item.key, item.values.length, item.sessions]), [["DM_LANG", 2, 2], ["DM_OPMODE", 2, 2]]);
  assert.deepEqual(fluidity.variedSettings[0].values.find((value) => value.value === null), { value: null, count: 1, installs: null }, "a session without the setting");
  assert.deepEqual(fluidity.sameSettings, ["DM_RENDER_SCALE=1.0"]);
});

test("a measure that only ever says 0, as the GPU's busy time on iOS, says nothing", () => {
  const idle = [sessionOf(1, { gpuBusyMsPerSecond: 0 }), sessionOf(2, { gpuBusyMsPerSecond: 0 })];
  assert.equal(build(idle).heat.gpuBusy, null);
  assert.equal(build([sessionOf(3, { gpuBusyMsPerSecond: 610 }), sessionOf(4, { gpuBusyMsPerSecond: 700 })]).heat.gpuBusy, 655);
});

test("a game counts among the hot ones from half an hour measured", () => {
  assert.equal(M.HOT_MINUTES, 30);
  const heat = build([
    // Twenty minutes of Mario Kart World, all of them hot: too few to tell.
    sessionOf(1, { thermal: { nominal: 0, fair: 0, serious: 20, critical: 0 }, minutes: 20 }),
    // Forty of Super Mario Odyssey, half of them hot.
    sessionOf(2, { game: "0100000000010000", thermal: { nominal: 20, fair: 0, serious: 20, critical: 0 }, minutes: 40 }),
  ]).heat;
  assert.deepEqual(heat.byGame.map((game) => [game.id, game.hotShare, game.minutes, game.iphones]), [["0100000000010000", 0.5, 40, 1]]);
});

test("the page opens on the first day with a report, a week at least, within the window", () => {
  const window = { from: "2026-10-14", today: TODAY };
  assert.deepEqual(M.shownDays(window, [{ day: "2026-11-09" }, { day: TODAY }]), M.dayList("2026-11-04", TODAY));
  assert.deepEqual(M.shownDays(window, [{ day: "2026-10-20" }, { day: TODAY }]), M.dayList("2026-10-20", TODAY));
  assert.deepEqual(M.shownDays(window, []), M.dayList("2026-10-14", TODAY));
  assert.deepEqual(M.shownDays({ from: "2026-11-08", today: TODAY }, [{ day: TODAY }]), M.dayList("2026-11-08", TODAY));
  assert.deepEqual(build([onDay("2026-11-09", eventOf(1, "app.opened", {}))]).days, M.dayList("2026-11-04", TODAY));
});

test("an error only the newest version sent is new; one older versions sent is not", () => {
  const signIn = { origin: "signIn", cause: "appleServer", stage: "account", kind: "invalidResponseFormat", error: "SideSign.ServerError 1" };
  const storage = { origin: "storage", cause: "offline", error: "NSPOSIXErrorDomain 60" };
  const model = build([
    eventOf(1, "error", signIn, { cartouche: "0.11.2" }),
    eventOf(2, "error", signIn, { cartouche: "0.11.2" }),
    eventOf(3, "error", storage, { cartouche: "0.11.1" }),
    eventOf(4, "error", storage, { cartouche: "0.11.2" }),
    eventOf(4, "error", storage, { cartouche: "0.11.2" }),
  ]);
  assert.deepEqual(model.errors.byCode.map((row) => [row.origin, row.newIn, row.iphones, row.count, row.versions]), [
    ["storage", null, 2, 3, ["0.11.2", "0.11.1"]],
    ["signIn", "0.11.2", 2, 2, ["0.11.2"]],
  ]);
  // With one version alone, nothing is new.
  assert.equal(build([eventOf(1, "error", signIn, { cartouche: "0.11.2" })]).errors.byCode[0].newIn, null);
});

test("the errors the newest version still sends come first, those it no longer sends last", () => {
  assert.equal(M.GONE_COPIES, 10);
  const error = (origin) => ({ origin, cause: "network", error: "NSPOSIXErrorDomain 60" });
  const older = { cartouche: "0.11.1" };
  const newer = { cartouche: "0.11.2" };
  const reports = [
    // Both versions sent it, on a copy each.
    eventOf(1, "error", error("storage"), older),
    eventOf(2, "error", error("storage"), newer),
    // The older version alone, on three copies.
    ...[3, 4, 5].map((n) => eventOf(n, "error", error("savesSync"), older)),
    // The newest alone.
    eventOf(6, "error", error("install"), newer),
  ];
  const states = (model) => model.errors.byCode.map((row) => [row.origin, row.state, row.lastIn]);
  // Two copies run the newest version: too few to say it no longer sends an error.
  assert.deepEqual(states(build(reports)), [
    ["storage", "still", "0.11.2"],
    ["install", "new", "0.11.2"],
    ["savesSync", null, "0.11.1"],
  ]);
  // Ten copies run it: the older version's error is gone from it, and goes last.
  const ten = [...reports, ...[7, 8, 9, 10, 11, 12, 13, 14].map((n) => eventOf(n, "app.opened", {}, newer))];
  assert.deepEqual(states(build(ten)), [
    ["storage", "still", "0.11.2"],
    ["install", "new", "0.11.2"],
    ["savesSync", "gone", "0.11.1"],
  ]);
  // With one version alone, none can tell.
  assert.deepEqual(states(build([eventOf(1, "error", error("storage"), newer)])), [["storage", null, "0.11.2"]]);
});

// The versions Cartouche published, as the deploy lists them from
// app/releases in the page's catalog (deploy.sh).
const PUBLISHED = { ...CATALOG, versions: ["0.11.1", "0.11.2"] };

test("a version Cartouche never published is never the newest, and comes after those it published", () => {
  // A copy built without Cartouche's packaging says LiveContainer's own
  // version, such as 3.8.14, and a copy built or signed elsewhere may say a
  // version Cartouche never published: neither is the newest, the
  // versions' table and the errors' versions put them last, and the filter
  // and the devices say so.
  const signIn = { origin: "signIn", cause: "appleServer", stage: "account", kind: "invalidResponseFormat", error: "SideSign.ServerError 1" };
  const storage = { origin: "storage", cause: "offline", error: "NSPOSIXErrorDomain 60" };
  const older = { cartouche: "0.11.1" };
  const newer = { cartouche: "0.11.2" };
  const elsewhere = { cartouche: "7.4.2" };
  const reports = [
    eventOf(1, "app.opened", {}, older),
    eventOf(1, "error", storage, older),
    // Three copies of the newest version met an error no published version sent before it.
    ...[2, 3, 4].flatMap((n) => [eventOf(n, "app.opened", {}, newer), eventOf(n, "error", signIn, newer)]),
    // A copy built elsewhere met it too, and the older version's.
    eventOf(5, "app.opened", {}, elsewhere),
    eventOf(5, "error", signIn, elsewhere),
    eventOf(5, "error", storage, elsewhere),
  ];
  const model = M.build(answer(reports.map(asRow)), PUBLISHED);
  const published = (rows, key) => rows.map((row) => [row[key], row.published]);
  assert.deepEqual(published(model.versions, "version"), [["0.11.2", true], ["0.11.1", true], ["7.4.2", false]]);
  assert.deepEqual(published(model.errors.byVersion, "version"), [["0.11.2", true], ["0.11.1", true], ["7.4.2", false]]);
  assert.deepEqual(published(model.options.versions, "value"), [["0.11.2", true], ["0.11.1", true], ["7.4.2", false]]);
  assert.deepEqual(published(model.devices.versions, "key"), [["0.11.2", true], ["0.11.1", true], ["7.4.2", false]]);
  assert.deepEqual(model.unpublished, ["7.4.2"]);
  // The errors, against the newest version published: the copy built
  // elsewhere does not make its error an old one.
  assert.equal(model.errors.newest, "0.11.2");
  assert.deepEqual(model.errors.byCode.map((row) => [row.origin, row.newIn, row.state, row.lastIn, row.versions]), [
    ["signIn", "0.11.2", "new", "0.11.2", ["0.11.2", "7.4.2"]],
    ["storage", null, null, "0.11.1", ["0.11.1", "7.4.2"]],
  ]);
  assert.deepEqual(model.attention.filter((item) => item.key === "newError").map((item) => [item.version, item.copies]), [["0.11.2", 4]]);
  // A page whose catalog lists no version counts every one as published.
  assert.ok(build(reports).versions.every((row) => row.published));
  assert.deepEqual(build(reports).unpublished, []);
});

test("an update goes from a version Cartouche published to a newer one; the other changes of version are said apart", () => {
  const model = M.build(answer([
    eventOf(1, "app.updated", { from: "0.11.1", to: "0.11.2" }, { cartouche: "0.11.2" }),
    eventOf(2, "app.updated", { from: "0.11.1", to: "0.11.2" }, { cartouche: "0.11.2" }),
    // An older version installed again over the newest.
    eventOf(3, "app.updated", { from: "0.11.2", to: "0.11.1" }, { cartouche: "0.11.1" }),
    // The newest over a copy built without Cartouche's packaging, and a
    // version never published over the newest.
    eventOf(4, "app.updated", { from: "7.4.2", to: "0.11.2" }, { cartouche: "0.11.2" }),
    eventOf(5, "app.updated", { from: "0.11.2", to: "0.11.3" }, { cartouche: "0.11.3" }),
  ].map(asRow)), PUBLISHED);
  assert.deepEqual(model.devices.updates.map((row) => [row.key, row.count]), [["0.11.1 → 0.11.2", 2]]);
  assert.deepEqual(model.devices.moves.map((row) => [row.key, row.count]), [["0.11.2 → 0.11.1", 1], ["0.11.2 → 0.11.3", 1], ["7.4.2 → 0.11.2", 1]]);
  const { count, copies, moves } = model.renewals.updates;
  assert.deepEqual([count, copies, moves], [2, 2, 3]);
});

test("the days of signature tell a signature of more than a week, the player's own certificate's or a paid account's", () => {
  // A free Apple ID's lasts 7 days, 6 whole ones once it is renewed; the
  // player's own certificate's, as long as its profile, up to a year.
  const model = build([1, 6, 6, 8, 340].map((days, index) => eventOf(index + 1, "app.opened", { signatureDays: days })));
  assert.deepEqual(model.devices.signature.map((bin) => [bin.label, bin.count]), [["0 ou 1 j", 1], ["2 ou 3 j", 0], ["4 à 7 j", 2], ["plus de 7 j", 2]]);
  assert.equal(model.renewals.signature, model.devices.signature);
});

test("a Mac whose model is not named Mac first, an iMac or a virtual Mac, is a Mac all the same", () => {
  for (const device of ["Mac16,12", "MacBookPro18,1", "Macmini9,1", "iMac21,1", "VirtualMac2,1"]) assert.ok(M.fromMac({ device }), device);
  for (const device of ["iPhone19,4", "iPad13,4", "CartoucheCloud1,1"]) assert.ok(!M.fromMac({ device }), device);
  // A game played on an iMac is the Macs', not an iPhone's.
  const model = build([sessionOf(1), sessionOf(2, { device: "iMac21,1", ios: "26.6", cartouche: "0.14.0" })]);
  assert.equal(model.totals.iphones, 1);
  assert.deepEqual([model.macPlay.sessions, model.macPlay.macs], [1, 1]);
});

test("what needs a look comes first, the most serious and the widest first", () => {
  const mac = (n, name, fields) => eventOf(100 + n, name, fields, { device: "Mac16,12", ios: "26.6", cartouche: "0.4.2", game: "0100000000010000" });
  const signIn = { origin: "signIn", cause: "appleServer", stage: "account", kind: "invalidResponseFormat", error: "SideSign.ServerError 1" };
  const crash = { kind: "crash", signal: 11, pc: "main+0x8903c8", lr: "main+0x8903bc" };
  const abort = { kind: "crash", signal: 6, pc: "__pthread_kill+0x8", lr: "pthread_kill+0x10c" };
  const model = build([
    // Three copies of the newest version stopped at the Apple sign-in, with an error no version sent before.
    ...[1, 2, 3].flatMap((n) => [eventOf(n, "app.opened", { setUp: false }, { cartouche: "0.11.2" }), eventOf(n, "error", signIn, { cartouche: "0.11.2" })]),
    // A game that drew no frame on two iPhones, in short sessions.
    ...[4, 5].map((n) => sessionOf(n, { game: "0100000000010000", fps: undefined, frames: 0, minutes: 2 })),
    // The same crash in the game's code on two iPhones, three sessions that went well, and one at the edge of its memory.
    ...[6, 7].map((n) => sessionOf(n, { end: crash })),
    sessionOf(8),
    sessionOf(9),
    sessionOf(10, { memory: { ...APP_REPORTS[0].memory, peakMiB: 6000 } }),
    // Another game aborts on two iPhones of five.
    ...[11, 12].map((n) => sessionOf(n, { game: "0400486024DEC000", end: abort })),
    ...[13, 14, 15].map((n) => sessionOf(n, { game: "0400486024DEC000" })),
    // An nxnative commit no Mac could build with.
    mac(1, "builder.failed", { nxnative: "deadbeef00aa", stage: "app build", cause: "app_build" }),
    mac(1, "builder.failed", { nxnative: "deadbeef00aa", stage: "app build", cause: "app_build" }),
    mac(2, "builder.failed", { nxnative: "deadbeef00aa", stage: "app build", cause: "app_build" }),
    mac(2, "builder.built", { nxnative: "0123456789ab", seconds: 1800 }),
  ]);
  assert.deepEqual(model.attention.map((item) => [item.key, item.tone, item.copies]), [
    ["signIn", "critical", 3],
    ["game", "critical", 2],
    ["build", "serious", 2],
    ["crash", "serious", 2],
    ["abort", "serious", 2],
    ["memory", "warning", 5],
    ["newError", "warning", 3],
  ]);
  const byKey = Object.fromEntries(model.attention.map((item) => [item.key, item]));
  assert.deepEqual([byKey.signIn.cause, byKey.signIn.causeCopies, byKey.signIn.section], ["appleServer", 3, "parcours"]);
  assert.deepEqual([byKey.game.game, byKey.game.status], ["0100000000010000", "none"]);
  // Its game on each of the two Macs, though the first tried twice.
  assert.deepEqual([byKey.build.commit, byKey.build.failed, byKey.build.regressions, byKey.build.stage], ["deadbeef00aa", 2, 0, "app build"]);
  assert.deepEqual([byKey.crash.signal, byKey.crash.pc, byKey.crash.count], [11, "main+0x8903c8", 2]);
  // An abort's address is the system's, whatever the game aborted for: it is the game's, with its sessions.
  assert.deepEqual([byKey.abort.game, byKey.abort.signal, byKey.abort.count, byKey.abort.sessions], ["0400486024DEC000", 6, 2, 5]);
  assert.deepEqual([byKey.memory.game, byKey.memory.peak, byKey.memory.limit], ["0400C3F00006E000", 6000, 6143]);
  assert.deepEqual([byKey.newError.version, byKey.newError.origin, byKey.newError.stage, byKey.newError.count], ["0.11.2", "signIn", "account", 3]);
  assert.equal(model.attentionMore, 0);
  // Below the thresholds, nothing.
  assert.deepEqual(build([eventOf(1, "app.opened", {}), sessionOf(1), sessionOf(2)]).attention, []);
});

test("hours without a counted frame may be a log that does not count them, and a game's aborts are said once", () => {
  assert.equal(M.UNCOUNTED_MINUTES, 30);
  const smo = "0100000000010000";
  const blank = (n, minutes) => sessionOf(n, { game: smo, fps: undefined, frames: 0, minutes });
  const pick = (model) => model.attention.map((item) => [item.key, item.tone, item.game, item.uncounted ?? null, item.cause ?? null]);
  // An hour on each of two iPhones without a frame counted: the verdict stays the game sheets', the point says why it may be.
  const uncounted = build([blank(1, 60), blank(2, 60)]);
  assert.equal(uncounted.games[0].verdict.status, "none");
  assert.deepEqual(pick(uncounted), [["game", "serious", smo, true, null]]);
  assert.equal(uncounted.attention[0].minutes, 120);
  assert.deepEqual(pick(build([blank(1, 5), blank(2, 5)])), [["game", "critical", smo, false, null]]);
  // A game that does not hold is not said again for its aborts; another game's, once, by its widest.
  const abort = { kind: "crash", signal: 6, pc: "__pthread_kill+0x8", lr: "pthread_kill+0x10c" };
  const model = build([
    ...[1, 2].map((n) => sessionOf(n, { game: smo, end: abort })),
    ...[3, 4].map((n) => sessionOf(n, { end: { ...abort, cause: "gpuLost" } })),
    ...[5, 6].map((n) => sessionOf(n, { end: abort })),
    ...[7, 8, 9, 10, 11, 12, 13, 14].map((n) => sessionOf(n)),
  ]);
  assert.deepEqual(pick(model), [["game", "serious", smo, false, null], ["abort", "serious", "0400C3F00006E000", null, "gpuLost"]]);
  // Past eight points, the others wait for the page to ask.
  const many = build([
    eventOf(50, "app.opened", {}, { cartouche: "0.11.1" }),
    ...Array.from({ length: 9 }, (_, index) => [1, 2].map((n) => eventOf(n, "error", { origin: "storage", cause: "network", error: "NSPOSIXErrorDomain " + (50 + index) }, { cartouche: "0.11.2" }))).flat(),
  ]);
  assert.deepEqual([many.attention.length, many.attentionMore, many.attentionRest.map((item) => item.key)], [8, 1, ["newError"]]);
});

test("a commit counts each game of each Mac once, as its last try ended, and the games that built before apart", () => {
  const mac = (n, name, game, fields) => eventOf(200 + n, name, fields, { device: "Mac16,7", ios: "27.2.1", cartouche: "0.6.1", game });
  const [smo, botw, pokopia, oot, splatoon] = ["0100000000010000", "01007EF00011E000", "0400A3A01EE4C000", "0400486024DEC000", "0400380020056000"];
  const split = { stage: "shader split", cause: "nxnative", reasons: "named" };
  const model = build([
    // Two Macs built their game with the commit before…
    mac(1, "builder.built", smo, { nxnative: "aaaaaaaaaaaa" }),
    mac(2, "builder.built", botw, { nxnative: "aaaaaaaaaaaa" }),
    // …which no longer builds with the next one.
    mac(1, "builder.failed", smo, { nxnative: "bbbbbbbbbbbb", ...split }),
    mac(2, "builder.failed", botw, { nxnative: "bbbbbbbbbbbb", ...split }),
    // A third Mac builds a game with it, and tries five times a game it never built, whose files stop the build.
    mac(3, "builder.built", oot, { nxnative: "bbbbbbbbbbbb" }),
    ...[1, 2, 3, 4, 5].map(() => mac(3, "builder.failed", pokopia, { nxnative: "bbbbbbbbbbbb", stage: "check v655360 files", cause: "nxnative", reasons: "forced,new" })),
    // A fourth tries four times, with a later commit, a game it never built: nothing builds with that commit, on one Mac.
    ...[1, 2, 3, 4].map(() => mac(4, "builder.failed", splatoon, { nxnative: "cccccccccccc", stage: "check v65536 files", cause: "crashed", reasons: "forced,new" })),
  ]);
  const commits = Object.fromEntries(model.builder.byCommit.map((row) => [row.commit, row]));
  const pick = (row) => [row.built, row.failed, row.tries, row.regressions, row.regressedMacs, row.macs, row.failedMacs, row.stage];
  assert.deepEqual(pick(commits.bbbbbbbbbbbb), [1, 3, 7, 2, 2, 3, 3, "shader split"]);
  assert.deepEqual(pick(commits.cccccccccccc), [0, 1, 4, 0, 0, 1, 1, "check v65536 files"]);
  assert.deepEqual(pick(commits.aaaaaaaaaaaa), [2, 0, 0, 0, 0, 2, 0, null]);
  // What needs a look: the commit that broke two Macs' games, not the Mac that tries again and again.
  assert.deepEqual(model.attention.filter((item) => item.key === "build").map((item) => [item.commit, item.copies, item.regressions, item.failed, item.stage]), [
    ["bbbbbbbbbbbb", 2, 2, 3, "shader split"],
  ]);
  // The failures: each try, of a game on each of four Macs.
  assert.deepEqual([model.builder.failed.count, model.builder.failed.macGames, model.builder.failed.macs], [11, 4, 4]);
  // A game that builds again after a failure with the same commit counts as built.
  const again = build([
    mac(5, "builder.failed", smo, { nxnative: "dddddddddddd", stage: "check v0 files", cause: "nxnative", reasons: "new" }),
    mac(5, "builder.built", smo, { nxnative: "dddddddddddd", reasons: "forced,new" }),
  ]);
  assert.deepEqual(pick(again.builder.byCommit[0]), [1, 0, 1, 0, 0, 1, 0, null]);
});

test("the renewals say what renewed each signature, those Cartouche made itself, and the copies a failure left stuck", () => {
  const failed = { origin: "renewal", error: "SideStore 1", cause: "device", stage: "ResignApp", kind: "noDevice", background: true };
  const model = build([
    eventOf(1, "app.opened", { signatureDays: 6 }),
    eventOf(1, "renewal.done", { seconds: 30, automatic: true, vpnOpened: true }),
    eventOf(1, "signature.renewed", { daysLeft: 7, via: "cartouche" }),
    // Failed, then reinstalled: renewed since.
    eventOf(2, "signature.renewed", { daysLeft: 7, via: "update" }),
    eventOf(2, "error", { ...failed, cause: "offline", stage: "PreflightChecks", background: false }),
    eventOf(2, "signature.renewed", { daysLeft: 7, via: "reinstall" }),
    // Renewed, then failed last, this week: stuck, as the two after it.
    eventOf(3, "renewal.done", { seconds: 50, automatic: false }),
    eventOf(3, "error", failed),
    eventOf(3, "app.opened", { signatureDays: 1 }),
    eventOf(4, "error", failed),
    eventOf(5, "error", failed),
    // A failure older than a signature lasts, the copy silent since: gone, not stuck.
    onDay("2026-10-20", eventOf(6, "error", failed)),
    // Before a renewal said what made it.
    eventOf(7, "signature.renewed", { daysLeft: 7 }),
  ]);
  const r = model.renewals;
  assert.deepEqual([r.renewed, r.renewedCopies], [4, 3]);
  assert.deepEqual(Object.fromEntries(r.via.map((row) => [row.key, row.count])), { cartouche: 1, update: 1, reinstall: 1, unsaid: 1 });
  assert.deepEqual([r.done, r.tried, r.through, r.failed, r.failedCopies], [2, 6, 2, 5, 5]);
  assert.deepEqual([r.automatic.yes, r.automatic.known, r.seconds], [1, 2, 40]);
  assert.deepEqual(r.why.map((row) => [row.stage, row.cause, row.count]), [["ResignApp", "device", 4], ["PreflightChecks", "offline", 1]]);
  assert.deepEqual([r.stuck, r.stuckCause.key, r.low], [3, "device", 1]);
  const [renewal] = model.attention;
  assert.deepEqual([renewal.key, renewal.copies, renewal.cause, renewal.causeCopies, renewal.section], ["renewal", 3, "device", 3, "renouvellements"]);
  assert.deepEqual([model.totals.renewals.copies, model.totals.renewals.through], [6, 2]);
  // Two copies stuck are not yet a point to look at.
  assert.deepEqual(build([eventOf(1, "error", failed), eventOf(2, "error", failed)]).attention, []);
});

test("where the games and the saves are kept, the games folders, and the saves synced on the iPhones and the Macs", () => {
  const mac = { device: "Mac16,12", ios: "26.6", cartouche: "0.7.1" };
  const model = build([
    eventOf(1, "app.opened", { storage: "smb", saves: "smb", gamesFolders: 2, tailscale: true }),
    eventOf(2, "app.opened", { storage: "mac", saves: "smb", gamesFolders: 1, tailscale: false }),
    // Before the folders were said.
    eventOf(3, "app.opened", { storage: "sftp", saves: "none" }),
    eventOf(4, "app.opened", { storage: "smb", saves: "drive", gamesFolders: 4 }),
    eventOf(1, "saves.synced", { step: "send", when: "after", during: 4, duringFailed: 1 }),
    eventOf(2, "saves.synced", { step: "fetch", when: "before" }),
    eventOf(101, "builder.saves", { step: "send", when: "during", place: "share" }, mac),
    eventOf(101, "builder.saves", { step: "same", when: "round", place: "share" }, mac),
    eventOf(1, "error", { origin: "storage", cause: "network", stage: "connect", background: true }),
    eventOf(2, "error", { origin: "saves", cause: "network", stage: "savesSync" }),
  ]);
  const st = model.storage;
  assert.deepEqual(st.games.map((row) => [row.key, row.count]), [["smb", 2], ["mac", 1], ["sftp", 1]]);
  assert.deepEqual(st.savesKind.map((row) => [row.key, row.count]), [["smb", 2], ["drive", 1], ["none", 1]]);
  assert.deepEqual([st.folders.map((row) => [row.key, row.count]), st.foldersKnown], [[["1", 1], ["2", 1], ["3+", 1]], 3]);
  assert.deepEqual([st.tailscale.yes, st.tailscale.known], [1, 2]);
  assert.deepEqual([st.errors.count, st.errors.copies, st.errors.background.share], [1, 1, 1]);
  const sv = st.saves;
  assert.deepEqual([sv.count, sv.iphones, sv.macs, sv.during, sv.duringFailed, sv.errors, sv.errorCopies], [4, 2, 1, 5, 1, 1, 1]);
  assert.deepEqual(Object.fromEntries(sv.steps.map((row) => [row.key, row.count])), { send: 2, fetch: 1, same: 1 });
  assert.deepEqual(Object.fromEntries(sv.moments.map((row) => [row.key, row.count])), { after: 1, before: 1, during: 1, round: 1 });
  // The Mac's saves are not an iPhone's.
  assert.equal(model.totals.iphones, 4);
});

test("a game's saves that wait for their storage count once, however often an iPhone tells them", () => {
  const game = { game: "0100000000010000" };
  const other = { game: "0100F2C0115B6000" };
  // One iPhone, in the order it made its reports.
  const told = [
    [{ step: "send", when: "after" }, game],
    // Away from the NAS, each time Cartouche comes back, for each game.
    [{ step: "offline", when: "after" }, game],
    [{ step: "offline", when: "after" }, other],
    [{ step: "offline", when: "after" }, game],
    [{ step: "offline", when: "after" }, other],
    // A game that played behind the console: its end counts.
    [{ step: "offline", when: "after", during: 0, duringFailed: 2 }, game],
    [{ step: "offline", when: "after" }, game],
    // The password changed: another reason, once too.
    [{ step: "failed", when: "after" }, game],
    [{ step: "failed", when: "after" }, game],
    // Home again: they go, and wait anew the next day.
    [{ step: "send", when: "after" }, game],
    [{ step: "offline", when: "after" }, game],
    [{ step: "offline", when: "after" }, game],
  ].map(([fields, about], index) => eventOf(1, "saves.synced", fields, { ...about, seq: 100 + index }));
  // Another iPhone's own wait, and the server's order, the newest first.
  const model = build([...told, eventOf(2, "saves.synced", { step: "offline", when: "after" }, { ...game, seq: 7 })].reverse());
  const sv = model.storage.saves;
  assert.deepEqual(Object.fromEntries(sv.steps.map((row) => [row.key, row.count])), { offline: 5, send: 2, failed: 1 });
  assert.deepEqual([sv.count, sv.iphones, sv.during, sv.duringFailed], [8, 2, 0, 2]);
});

test("each game installed says where it came from, and how its Mac was reached", () => {
  const game = { game: "0100000000010000" };
  const model = build([
    eventOf(1, "game.installed", { version: "1.0.0", from: "mac", link: "cable" }, game),
    eventOf(2, "game.installed", { from: "mac", link: "network" }, game),
    eventOf(3, "game.installed", { from: "cloud" }, game),
    eventOf(4, "game.installed", { from: "smb", folder: "other" }, game),
    // A game of the NAS, which the Mac read on its Ethernet and passed on
    // through the cable (decision 162): from the NAS, not the Mac.
    eventOf(9, "game.installed", { from: "smb", link: "relay" }, game),
    // Before 0.15.0, whether it came from the games folder, or nothing.
    eventOf(5, "game.installed", { fromStorage: true }, game),
    eventOf(6, "game.installed", { fromStorage: false }, game),
    eventOf(7, "game.installed", {}, game),
    eventOf(3, "app.opened", { cloud: true }),
    eventOf(8, "app.opened", { cloud: false }),
    eventOf(3, "error", { origin: "install", from: "cloud", cause: "network", stage: "download" }),
    eventOf(4, "error", { origin: "install", from: "smb", cause: "network", stage: "download" }),
  ]);
  assert.equal(model.installs.count, 8);
  assert.deepEqual(Object.fromEntries(model.installs.from.map((row) => [row.key, row.count])), { mac: 2, cloud: 1, smb: 2, storage: 1, file: 1 });
  assert.equal(model.installs.fromKnown, 7);
  assert.deepEqual(model.installs.link.map((row) => [row.key, row.count]), [["cable", 1], ["network", 1]]);
  assert.equal(model.installs.relayed, 1);
  assert.deepEqual([model.installs.otherFolder.yes, model.installs.otherFolder.known], [1, 1]);
  const iphone = model.cloud.iphone;
  assert.deepEqual([iphone.installs, iphone.copies, iphone.linked.yes, iphone.linked.known, iphone.failed], [1, 1, 1, 2, 1]);
  assert.deepEqual(iphone.byCause.map((row) => [row.key, row.count]), [["network", 1]]);
});

test("Cartouche Cloud's builds, why they failed and what its page refused, apart from the iPhones and the Macs", () => {
  const platform = { device: "CartoucheCloud1,1", ios: "0", cartouche: "1.0", memoryLimitMiB: undefined, increasedMemoryLimit: undefined };
  const cloud = (name, fields, game) => eventOf(900, name, fields, { ...platform, game });
  const odyssey = "0100000000010000";
  const kart = "0400C3F00006E000";
  const model = build([
    eventOf(1, "app.opened", {}),
    cloud("cloud.built", { minutes: 40, gigabytes: 6.5, nxnative: "6c3aeb3d70a1" }, odyssey),
    cloud("cloud.built", { minutes: 60, gigabytes: 8.5, nxnative: "6c3aeb3d70a1" }, kart),
    cloud("cloud.failed", { step: "build", stage: "shaders", cause: "tables", nxnative: "8d62601f0000" }, odyssey),
    cloud("cloud.failed", { step: "build", stage: "shaders", cause: "tables", nxnative: "8d62601f0000" }, kart),
    cloud("cloud.failed", { step: "fetch" }, kart),
    cloud("cloud.refused", { code: "unopened", kind: "packages" }),
    cloud("cloud.refused", { code: "unopened", kind: "packages" }),
    cloud("cloud.refused", { code: "heavy", kind: "zip" }),
  ]);
  const c = model.cloud;
  assert.deepEqual([c.events, c.built, c.failed, c.minutes, c.gigabytes], [8, 2, 3, 50, 7.5]);
  assert.deepEqual(c.why.map((row) => [row.step, row.stage, row.cause, row.count, row.games, row.commit]), [
    ["build", "shaders", "tables", 2, 2, "8d62601f0000"],
    ["fetch", null, null, 1, 1, null],
  ]);
  assert.deepEqual(c.games.map((row) => [row.id, row.built, row.failed]), [[kart, 1, 2], [odyssey, 1, 1]]);
  assert.deepEqual([c.refused.map((row) => [row.key, row.count]), c.refusedKinds.map((row) => [row.key, row.count]), c.refusedCount], [[["unopened", 2], ["heavy", 1]], [["packages", 2], ["zip", 1]], 3]);
  assert.deepEqual([model.totals.cloud.built, model.totals.cloud.failed, model.totals.cloud.share], [2, 3, 0.4]);
  // The same failure twice is a point to look at; once is not.
  assert.deepEqual(model.attention.map((item) => [item.key, item.copies, item.step, item.cause, item.commit]), [["cloud", 2, "build", "tables", "8d62601f0000"]]);
  // The platform is no iPhone, no Mac, and no version of Cartouche.
  assert.equal(model.totals.iphones, 1);
  assert.equal(model.builder.events, 0);
  assert.ok(!model.options.versions.some((row) => row.value === "1.0"));
  assert.ok(!model.options.devices.some((row) => row.value === "CartoucheCloud1,1"));
});

test("a Mac's failures say the Builder's step and its cause, and the console's errors theirs", () => {
  const mac = (n, name, fields) => eventOf(100 + n, name, fields, { device: "Mac16,12", ios: "26.6", cartouche: "0.7.1", game: "0100000000010000" });
  const model = build([
    mac(1, "builder.failed", { stage: "shaders", cause: "tables" }),
    mac(2, "builder.failed", { stage: "shaders", cause: "tables" }),
    mac(2, "builder.failed", { cause: "no_space" }),
    mac(1, "error", { origin: "storage", cause: "network", stage: "connect" }),
    mac(2, "error", { origin: "storage", cause: "network", stage: "connect" }),
    mac(2, "error", { origin: "saves", cause: "noSpace" }),
  ]);
  assert.deepEqual(model.builder.failed.whys.map((row) => [row.stage, row.cause, row.count, row.installs]), [["shaders", "tables", 2, 2], ["?", "no_space", 1, 1]]);
  assert.deepEqual(model.builder.console.map((row) => [row.origin, row.cause, row.count]), [["storage", "network", 2], ["saves", "noSpace", 1]]);
  // A Mac's error is not an iPhone's.
  assert.equal(model.errors.count, 0);
});

test("the renewals Cartouche for Mac made of Cartouche on the iPhones, apart from the iPhones' own", () => {
  const mac = (n, name, fields) => eventOf(300 + n, name, fields, { device: "Mac16,12", ios: "26.6", cartouche: "0.9.0" });
  const model = build([
    eventOf(1, "signature.renewed", { daysLeft: 7, via: "mac" }),
    mac(1, "builder.renewed", { asked: false, daysGiven: 6, daysLeft: 1, due: "now", link: "usb", recorded: true, refreshedSession: false, registeredAppId: false, seconds: 3.2 }),
    mac(1, "builder.renewed", { asked: true, daysGiven: 6, daysLeft: 0, due: "now", link: "network", recorded: true, refreshedSession: true, registeredAppId: false, seconds: 5.0 }),
    mac(2, "builder.renewFailed", { asked: false, code: -22406, daysLeft: 1, due: "now", kind: "session-ended", stage: "session" }),
    mac(2, "builder.renewFailed", { asked: false, daysLeft: 0, due: "now", kind: "session-ended", stage: "session" }),
    mac(3, "builder.renewFailed", { asked: true, daysLeft: -1, due: "expired", kind: "iphone-refused", stage: "iphone" }),
    mac(2, "builder.appleSignIn", { result: "signed-in", seconds: 40 }),
    // Its certificate gone: installed over itself, once after an account full.
    mac(1, "builder.renewFailed", { asked: true, code: 7460, daysLeft: 1, due: "now", how: "install", kind: "no-certificate-left", stage: "apple" }),
    mac(1, "builder.reinstalled", { asked: false, daysGiven: 6, daysLeft: -1, due: "expired", link: "usb", refreshedSession: false, seconds: 48.3, updated: true }),
  ]);
  const r = model.renewals;
  assert.deepEqual(Object.fromEntries(r.via.map((row) => [row.key, row.count])), { mac: 1 });
  assert.deepEqual([r.mac.done, r.mac.macs, r.mac.asked.yes, r.mac.cable.yes, r.mac.seconds], [2, 1, 1, 1, 4.1]);
  assert.deepEqual([r.mac.failed, r.mac.failedMacs], [4, 3]);
  assert.deepEqual(r.mac.kinds.map((row) => [row.key, row.count, row.installs]), [["session-ended", 2, 1], ["iphone-refused", 1, 1], ["no-certificate-left", 1, 1]]);
  assert.deepEqual([r.mac.reinstalled, r.mac.reinstalledAsked.yes, r.mac.reinstallFailed], [1, 0, 1]);
  assert.deepEqual(r.mac.signIns.map((row) => [row.key, row.count]), [["signed-in", 1]]);
  // Not the iPhones' own renewals, nor their failures.
  assert.deepEqual([r.done, r.tried, r.failed], [0, 0, 0]);
  assert.equal(model.totals.iphones, 1);
});

test("the sample data fills every section, and is the same each time", () => {
  const first = M.demo(28, CATALOG, NOW);
  assert.equal(JSON.stringify(first), JSON.stringify(M.demo(28, CATALOG, NOW)));
  assert.equal(first.demo, true);
  const model = M.build(first, CATALOG);
  assert.equal(model.days.length, 28);
  assert.equal(model.totals.iphones, 59);
  assert.equal(model.arrivals.copies, model.totals.iphones - 12, "the dozen iPhones that started before the window, and the new copies");
  assert.equal(model.builder.macs, 2);
  assert.deepEqual(model.builder.deviceLanguages.map((item) => item.key), ["fr"]);
  assert.ok(model.devices.deviceLanguages.length >= 4, "the iPhones' own languages");
  assert.ok(model.games.length >= 6);
  assert.ok(model.games.some((game) => game.name === "Super Mario Odyssey" && game.cover === "co1mxf"));
  assert.ok(model.games.every((game) => !game.tightest || game.tightest.ratio < 1), "no game past its iPhone's limit");
  for (const [name, value] of Object.entries({
    sessions: model.totals.sessions,
    errors: model.errors.count,
    crashes: model.endings.crashes.length,
    installs: model.installs.count,
    renewals: model.devices.renewals,
    macRenewals: model.renewals.mac.done,
    macRenewFailed: model.renewals.mac.failed,
    updates: model.devices.updates.length,
    built: model.builder.built.count,
    signedIn: model.errors.signIn.succeeded,
    signInFailures: model.errors.signIn.failed,
    causes: model.errors.byCause.length,
    issues: model.problems.github.issues.length,
    slowest: model.fluidity.low5Measured,
    fold: model.fluidity.fold?.known ?? 0,
    gpuLost: model.endings.gpuLost.count,
    stuck: model.journey.stuckCopies,
    blockers: model.journey.blockers.length,
    versions: model.versions.length,
    models: model.compatibility.models.length,
    attention: model.attention.length,
    commits: model.builder.byCommit.length,
    macSessions: model.macPlay.sessions,
    macGames: model.macGames.length,
    renewed: model.renewals.renewed,
    renewalsDone: model.renewals.done,
    renewalsFailed: model.renewals.failed,
    renewalsStuck: model.renewals.stuck,
    imported: model.renewals.imported.length,
    folders: model.storage.foldersKnown,
    savesSynced: model.storage.saves.count,
    savesDuring: model.storage.saves.during,
    macSaves: model.storage.saves.macs,
    installFrom: model.installs.from.length,
    installLink: model.installs.link.length,
    installRelayed: model.installs.relayed,
    cloudBuilt: model.cloud.built,
    cloudFailed: model.cloud.why.length,
    cloudRefused: model.cloud.refusedCount,
    cloudInstalls: model.cloud.iphone.installs,
    cloudLinked: model.cloud.iphone.linked?.yes ?? 0,
    arrivalWeeks: model.arrivals.weeks.filter((week) => !week.all.few).length,
    arrivalModes: M.ARRIVAL_MODES.filter((mode) => model.arrivals.period.modes[mode].copies >= M.LEAST).length,
    arrivalPaths: model.arrivals.paths.filter((path) => path.copies >= M.LEAST).length,
    arrivalTunnels: model.arrivals.period.all.steps.tunnel.yes,
    arrivalsReturned: model.arrivals.period.all.steps.returned.yes,
    wireGuardTaken: model.arrivals.measured.find((step) => step.key === "wireGuard").taken,
    tunnelAfterBanner: model.arrivals.measured.find((step) => step.key === "tunnelBanner").taken,
    folderChosen: model.arrivals.measured.find((step) => step.key === "gamesFolder").taken,
    cloudLinkedOnPage: model.arrivals.measured.find((step) => step.key === "cloudPage").taken,
    cloudGames: model.arrivals.measured.find((step) => step.key === "cloudGame").taken,
    checkCopies: model.checks.copies,
    checkTroubled: model.checks.troubled,
    checkMended: model.checks.mended,
    checkReasons: model.checks.reasons.filter((row) => row.first >= M.LEAST).length,
    checkFixes: model.checks.fixes.filter((row) => row.copies >= M.LEAST).length,
  })) {
    assert.ok(value > 0, name);
  }
  for (const step of model.arrivals.measured) {
    for (const button of step.tapped) {
      assert.ok(button.copies > 0, `${step.key}: ${button.offer}`);
      // Where a share sheet sent what it shares, from three copies at least.
      if (button.sent) assert.ok(button.sent.some((kind) => kind.copies >= M.LEAST), `${step.key}: ${button.offer}'s share sheet`);
    }
  }
  assert.ok(model.journey.steps.every((step, index) => !index || step.copies <= model.journey.steps[index - 1].copies), "each step holds fewer copies than the one before");
  const year = M.build(M.demo(365, CATALOG, NOW), CATALOG);
  assert.equal(year.days.length, 365);
});

test("the days of the window, across months and years", () => {
  assert.deepEqual(M.dayList("2026-12-30", "2027-01-02"), ["2026-12-30", "2026-12-31", "2027-01-01", "2027-01-02"]);
  assert.deepEqual(M.dayList("2026-11-10", "2026-11-10"), ["2026-11-10"]);
});
