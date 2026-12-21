// Tests of the telemetry dashboard's Worker (telemetry/dashboard/worker.js),
// which opens only behind Cloudflare Access, reads the database a page at a
// time and serves the page whole, its scripts written into it; and, with
// Node's own SQLite, the reports Cartouche makes (app-reports.json) from the
// telemetry server to the page's sums. What the page sums up is
// model.test.js's, the page as a browser runs it page.test.js's.
//
//     node --import ./telemetry/test/text-modules.mjs --test telemetry/test/dashboard.test.js

import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { afterEach, beforeEach, test } from "node:test";

import dashboard, {
  LIMITS,
  PAGE,
  REPORT,
  SCRIPTS,
  SESSION,
  SQL,
  data,
  daysAsked,
  forgetAccessKeys,
  inlined,
  problemsOnGitHub,
  teamDomain,
  verifyAccessToken,
  viewer,
} from "../dashboard/worker.js";
import telemetry, { resetThrottle } from "../worker.js";
import { APP_REPORTS, CATALOG, M, NOW, TODAY, asRow } from "./page.mjs";

const SCHEMA_SQL = readFileSync(new URL("../schema.sql", import.meta.url), "utf8");

const TEAM = "https://cartouche.cloudflareaccess.com";
const AUD = "4714c1358e65fe4b408ad6d432a5f878f08194bdb4752441fd56faefa9b2b6f2";
const SIGNED_IN = { access: { aud: AUD, getIdentity: async () => ({ email: "player@example.com" }) } };

let realFetch;
beforeEach(() => {
  realFetch = globalThis.fetch;
  forgetAccessKeys();
});
afterEach(() => {
  globalThis.fetch = realFetch;
});

function get(path, headers = {}) {
  return new Request(`https://cartouche-dashboard.example.workers.dev${path}`, { headers });
}

// MARK: A stand-in for D1

// The reports as the page query answers them: newest first, as rows of
// the dashboard's columns, the way D1 writes them (test_dashboard.py
// checks the SQL itself on SQLite).
class PagedD1 {
  constructor(count = 0) {
    this.rows = Array.from({ length: count }, (_, index) => ({
      rowid: index + 1,
      day: TODAY,
      row: ["event", TODAY, "8c1f6c2e", index + 1, "iPhone19,4", "27.3", "0.10.0", "fr", 6143, true, null, "app.opened", { games: 3 }],
    }));
    this.received = [{ day: TODAY, reports: 12, installs: 2 }, { day: "2026-11-09", reports: 30, installs: 3 }];
    this.problems = { waiting: 1, today: 2 };
    this.largest = Infinity;
    this.down = false;
    this.calls = [];
  }

  prepare(sql) {
    return { bind: (...args) => ({ sql, args, all: () => this.answer(sql, args) }) };
  }

  async batch(statements) {
    const answers = [];
    for (const statement of statements) answers.push(await this.answer(statement.sql, statement.args));
    return answers;
  }

  async answer(sql, args) {
    this.calls.push(sql);
    if (this.down) throw new Error("D1 is away");
    switch (sql) {
      case SQL.first: {
        const found = this.rows.filter((row) => row.day >= args[0])[0];
        return { results: found ? [{ first: found.rowid }] : [], meta: { rows_read: found ? 1 : 0 } };
      }
      case SQL.received:
        return { results: this.received.filter((row) => row.day >= args[0]), meta: { rows_read: 5 } };
      case SQL.problems:
        return { results: [this.problems], meta: { rows_read: 3, size_after: 524288 } };
      case SQL.page: {
        const [lowest, below, size, from] = args;
        if (size > this.largest) throw new Error("D1_ERROR: string or blob too big: SQLITE_TOOBIG");
        const page = this.rows
          .filter((row) => row.rowid >= lowest && row.rowid < below && row.day >= from)
          .sort((a, b) => b.rowid - a.rowid)
          .slice(0, size);
        return {
          results: [{ rows: JSON.stringify(page.map((row) => row.row)), next: page.length ? page[page.length - 1].rowid : null, n: page.length }],
          meta: { rows_read: page.length, size_after: 1048576 },
        };
      }
      default:
        throw new Error(`a statement the dashboard does not make: ${sql}`);
    }
  }
}

// MARK: Cloudflare Access

test("without Cloudflare Access, the page says it is closed and no data leaves", async () => {
  const db = new PagedD1(3);
  const env = { DB: db };
  const page = await dashboard.fetch(get("/"), env, {}, NOW);
  assert.equal(page.status, 403);
  const text = await page.text();
  assert.match(text, /Ce tableau de bord est fermé/);
  assert.doesNotMatch(text, /\{\{nonce\}\}/);
  assert.match(page.headers.get("content-security-policy"), /script-src 'nonce-[A-Za-z0-9_-]{24}'/);
  const answer = await dashboard.fetch(get("/data"), env, {}, NOW);
  assert.equal(answer.status, 403);
  assert.equal(answer.headers.get("content-type"), "application/json; charset=utf-8");
  assert.deepEqual(await answer.json(), { error: "Cloudflare Access did not sign this request in" });
  assert.equal(db.calls.length, 0);
});

test("a header that looks like Access's is not enough", async () => {
  const env = { DB: new PagedD1(1) };
  const forged = await dashboard.fetch(get("/data", { "cf-access-authenticated-user-email": "player@example.com", "cf-access-jwt-assertion": "a.b.c" }), env, {}, NOW);
  assert.equal(forged.status, 403);
});

test("signed in by Access, the page and its data open", async () => {
  const env = { DB: new PagedD1(2) };
  const page = await dashboard.fetch(get("/"), env, SIGNED_IN, NOW);
  assert.equal(page.status, 200);
  const text = await page.text();
  const csp = page.headers.get("content-security-policy");
  const nonce = /script-src 'nonce-([^']+)'/.exec(csp)[1];
  assert.match(csp, new RegExp(`style-src 'nonce-${nonce}'`));
  assert.match(csp, /img-src 'self' data: https:\/\/images\.igdb\.com;/);
  assert.match(csp, /connect-src 'self';/);
  assert.match(csp, /frame-ancestors 'none'/);
  assert.equal(text.split(`nonce="${nonce}"`).length - 1, 1 + Object.keys(SCRIPTS).length, "its style and each of its scripts");
  assert.doesNotMatch(text, /\{\{nonce\}\}/);
  for (const [name, value] of [["cache-control", "no-store"], ["x-frame-options", "DENY"], ["x-robots-tag", "noindex, nofollow"], ["referrer-policy", "no-referrer"]]) {
    assert.equal(page.headers.get(name), value, name);
  }
  const answer = await dashboard.fetch(get("/data?days=7"), env, SIGNED_IN, NOW);
  assert.equal(answer.status, 200);
  const body = await answer.json();
  assert.equal(body.viewer, "player@example.com");
  assert.equal(body.days, 7);
  assert.equal(body.from, "2026-11-04");
});

test("each page gets a nonce of its own", async () => {
  const env = { DB: new PagedD1() };
  const nonces = new Set();
  for (let index = 0; index < 3; index += 1) {
    const page = await dashboard.fetch(get("/"), env, SIGNED_IN, NOW);
    nonces.add(/'nonce-([^']+)'/.exec(page.headers.get("content-security-policy"))[1]);
  }
  assert.equal(nonces.size, 3);
});

test("Access's identity out of reach still signs in, without an address", async () => {
  const who = await viewer(get("/"), {}, { access: { aud: AUD, getIdentity: async () => { throw new Error("no identity"); } } }, NOW);
  assert.deepEqual(who, { email: null });
});

test("only GET, on the page and its data", async () => {
  const env = { DB: new PagedD1() };
  const post = await dashboard.fetch(new Request("https://cartouche-dashboard.example.workers.dev/data", { method: "POST", body: "{}" }), env, SIGNED_IN, NOW);
  assert.equal(post.status, 405);
  const other = await dashboard.fetch(get("/v1/reports"), env, SIGNED_IN, NOW);
  assert.equal(other.status, 404);
});

test("the team's address, from its name or its address, and nothing else", () => {
  for (const value of ["cartouche", "Cartouche", "cartouche.cloudflareaccess.com", "https://cartouche.cloudflareaccess.com", "https://cartouche.cloudflareaccess.com/", " cartouche "]) {
    assert.equal(teamDomain(value), TEAM, value);
  }
  for (const value of ["", "evil.example.com", "https://cartouche.cloudflareaccess.com.evil.example", "http://cartouche.cloudflareaccess.com", "-cartouche", "car touche", undefined, null, 7]) {
    assert.equal(teamDomain(value), undefined, String(value));
  }
});

// The tokens of Access's: RS256, signed with a key of the team's certs.
const base64url = (value) => Buffer.from(value).toString("base64url");
async function team(kid = "key-1") {
  const pair = await crypto.subtle.generateKey(
    { name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256" },
    true,
    ["sign", "verify"],
  );
  const jwk = await crypto.subtle.exportKey("jwk", pair.publicKey);
  return { pair, key: { kid, kty: "RSA", alg: "RS256", use: "sig", e: jwk.e, n: jwk.n } };
}
async function token(pair, claims = {}, header = {}) {
  const head = base64url(JSON.stringify({ alg: "RS256", kid: "key-1", typ: "JWT", ...header }));
  const body = base64url(
    JSON.stringify({ iss: TEAM, aud: [AUD], email: "player@example.com", sub: "1", iat: NOW / 1000, nbf: NOW / 1000, exp: NOW / 1000 + 3600, ...claims }),
  );
  const signature = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", pair.privateKey, new TextEncoder().encode(`${head}.${body}`));
  return `${head}.${body}.${base64url(new Uint8Array(signature))}`;
}
function certs(...keys) {
  const fetched = [];
  globalThis.fetch = async (url) => {
    fetched.push(String(url));
    if (String(url) === `${TEAM}/cdn-cgi/access/certs`) return Response.json({ keys });
    return new Response("", { status: 404 });
  };
  return fetched;
}
const ENV = { ACCESS_TEAM_DOMAIN: "cartouche", ACCESS_AUD: AUD };

test("behind a hostname's Access application, its token signs in", async () => {
  const { pair, key } = await team();
  const fetched = certs(key);
  const env = { ...ENV, DB: new PagedD1(1) };
  const answer = await dashboard.fetch(get("/data", { "cf-access-jwt-assertion": await token(pair) }), env, {}, NOW);
  assert.equal(answer.status, 200);
  assert.equal((await answer.json()).viewer, "player@example.com");
  assert.deepEqual(fetched, [`${TEAM}/cdn-cgi/access/certs`]);
  // The keys stay known.
  await dashboard.fetch(get("/data", { "cf-access-jwt-assertion": await token(pair) }), env, {}, NOW + 1000);
  assert.equal(fetched.length, 1);
});

test("a token of another application, another team, out of its time or not signed by the team is refused", async () => {
  const { pair, key } = await team();
  const other = await team();
  certs(key);
  const refused = [
    await token(pair, { aud: ["0".repeat(64)] }),
    await token(pair, { iss: "https://other.cloudflareaccess.com" }),
    await token(pair, { exp: NOW / 1000 - LIMITS.leeway - 1 }),
    await token(pair, { exp: undefined }),
    await token(pair, { nbf: NOW / 1000 + LIMITS.leeway + 60 }),
    await token(other.pair),
    await token(pair, {}, { alg: "HS256" }),
    await token(pair, {}, { alg: "none" }),
    (await token(pair)).replace(/\.[^.]+\./, `.${base64url(JSON.stringify({ iss: TEAM, aud: [AUD], email: "someone@example.com", exp: NOW / 1000 + 3600 }))}.`),
    "not.a.token",
    "",
    "x".repeat(20000),
  ];
  for (const [index, value] of refused.entries()) {
    assert.equal(await verifyAccessToken(value, TEAM, AUD, NOW), undefined, `token ${index}`);
  }
  assert.ok(await verifyAccessToken(await token(pair, { aud: AUD }), TEAM, AUD, NOW), "aud as a string");
});

test("without the team and the application, a token is not read", async () => {
  const { pair, key } = await team();
  const fetched = certs(key);
  const signed = await token(pair);
  for (const env of [{}, { ACCESS_TEAM_DOMAIN: "cartouche" }, { ACCESS_AUD: AUD }, { ACCESS_TEAM_DOMAIN: "evil.example.com", ACCESS_AUD: AUD }, { ACCESS_TEAM_DOMAIN: "cartouche", ACCESS_AUD: "short" }]) {
    assert.equal(await viewer(get("/", { "cf-access-jwt-assertion": signed }), env, {}, NOW), undefined);
  }
  assert.equal(fetched.length, 0);
});

test("a key the team signs with anew is fetched, at most once a minute", async () => {
  const first = await team("key-1");
  const second = await team("key-2");
  const fetched = certs(first.key);
  assert.ok(await verifyAccessToken(await token(first.pair), TEAM, AUD, NOW));
  const rotated = await token(second.pair, {}, { kid: "key-2" });
  assert.equal(await verifyAccessToken(rotated, TEAM, AUD, NOW + 1000), undefined);
  assert.equal(fetched.length, 1);
  certs(first.key, second.key);
  assert.ok(await verifyAccessToken(rotated, TEAM, AUD, NOW + 61000));
});

test("Access's keys out of reach sign nobody in", async () => {
  const { pair } = await team();
  globalThis.fetch = async () => {
    throw new TypeError("fetch failed");
  };
  assert.equal(await verifyAccessToken(await token(pair), TEAM, AUD, NOW), undefined);
});

// MARK: The data

test("the days asked, from 1 to 400, 28 without asking", () => {
  const days = (query) => daysAsked(new URL(`https://dashboard.example/data${query}`));
  assert.equal(days(""), 28);
  assert.equal(days("?days=7"), 7);
  assert.equal(days("?days=365"), 365);
  assert.equal(days("?days=0"), 1);
  assert.equal(days("?days=9999"), LIMITS.days);
  for (const query of ["?days=", "?days=abc", "?days=-3", "?days=1e3", "?days=12345", "?days=7.5"]) assert.equal(days(query), 28, query);
});

test("the reports go a page at a time, newest first, as D1 wrote them", async () => {
  const db = new PagedD1(4500);
  const text = await data({ DB: db }, { email: "player@example.com" }, NOW, 28);
  const body = JSON.parse(text);
  assert.equal(body.count, 4500);
  assert.equal(body.truncated, false);
  assert.equal(body.reports.length, 4500);
  assert.deepEqual(body.reports.slice(0, 2).map((row) => row[3]), [4500, 4499]);
  assert.equal(body.reports.at(-1)[3], 1);
  assert.deepEqual(body.columns, { report: REPORT, session: SESSION });
  assert.deepEqual(body.received, { today: 12, yesterday: 30, installsToday: 2 });
  assert.deepEqual({ waiting: body.problems.waiting, today: body.problems.today, github: body.problems.github }, { waiting: 1, today: 2, github: null });
  assert.deepEqual(body.database, { bytes: 1048576, rowsRead: 1 + 5 + 3 + 4500 });
  assert.equal(db.calls.filter((sql) => sql === SQL.page).length, 3);
  assert.equal(body.generated, new Date(NOW).toISOString());
});

test("a window without reports sends none", async () => {
  const body = JSON.parse(await data({ DB: new PagedD1(0) }, null, NOW, 28));
  assert.equal(body.count, 0);
  assert.deepEqual(body.reports, []);
  assert.equal(body.viewer, null);
});

test("past the queries of one request, the newest reports go, and the answer says it is cut", async () => {
  const saved = { ...LIMITS };
  try {
    LIMITS.page = 10;
    LIMITS.smallestPage = 2;
    const db = new PagedD1(10 * LIMITS.queries);
    const body = JSON.parse(await data({ DB: db }, null, NOW, 28));
    assert.equal(body.truncated, true);
    assert.equal(body.count, 10 * (LIMITS.queries - 3));
    assert.equal(body.reports[0][3], 10 * LIMITS.queries);
    assert.equal(db.calls.length, LIMITS.queries);
  } finally {
    Object.assign(LIMITS, saved);
  }
});

test("a page too long for D1 comes again in smaller pages, every report once", async () => {
  const db = new PagedD1(2600);
  db.largest = 600;
  const body = JSON.parse(await data({ DB: db }, null, NOW, 28));
  assert.equal(body.count, 2600);
  assert.equal(new Set(body.reports.map((row) => row[3])).size, 2600);
  assert.equal(body.truncated, false);
});

test("the database out of reach, the page is told to try again", async () => {
  const db = new PagedD1(10);
  db.down = true;
  const answer = await dashboard.fetch(get("/data"), { DB: db }, SIGNED_IN, NOW);
  assert.equal(answer.status, 503);
  assert.deepEqual(await answer.json(), { error: "The database cannot be read right now" });
  const tooLong = new PagedD1(10);
  tooLong.largest = 1;
  assert.equal((await dashboard.fetch(get("/data"), { DB: tooLong }, SIGNED_IN, NOW)).status, 503);
});

// MARK: Problems on GitHub

const REPOSITORY = "cartouche-app/cartouche-reports";
const GITHUB_TOKEN = "github_pat_for_the_tests";

test("the problems' issues come from GitHub without their bodies", async () => {
  const asked = [];
  globalThis.fetch = async (url, init) => {
    asked.push({ url: String(url), init });
    return Response.json({
      data: {
        repository: {
          open: { totalCount: 2 },
          closed: { totalCount: 5 },
          issues: { nodes: [{ number: 7, title: "Le jeu se ferme", state: "OPEN", createdAt: "2026-11-10T08:00:00Z", closedAt: null, url: "https://github.com/x/y/issues/7", comments: { totalCount: 1 }, labels: { nodes: [{ name: "bug" }] } }] },
        },
      },
    });
  };
  const found = await problemsOnGitHub({ PROBLEMS_REPOSITORY: REPOSITORY, PROBLEMS_TOKEN: GITHUB_TOKEN });
  assert.deepEqual(found, {
    repository: REPOSITORY,
    open: 2,
    closed: 5,
    issues: [{ number: 7, title: "Le jeu se ferme", state: "OPEN", created: "2026-11-10T08:00:00Z", closed: null, url: "https://github.com/x/y/issues/7", comments: 1, labels: ["bug"] }],
  });
  assert.equal(asked.length, 1);
  assert.equal(asked[0].url, "https://api.github.com/graphql");
  assert.equal(asked[0].init.headers.authorization, `Bearer ${GITHUB_TOKEN}`);
  const query = JSON.parse(asked[0].init.body);
  assert.doesNotMatch(query.query, /\bbody\b/);
  assert.deepEqual(query.variables, { owner: "cartouche-app", name: "cartouche-reports", count: LIMITS.issues });
});

test("without the token, or GitHub away, the page says so and the token never shows", async () => {
  let asked = 0;
  globalThis.fetch = async () => {
    asked += 1;
    return new Response("{}", { status: 401 });
  };
  assert.equal(await problemsOnGitHub({ PROBLEMS_REPOSITORY: REPOSITORY }), undefined);
  assert.equal(await problemsOnGitHub({ PROBLEMS_REPOSITORY: "not a repository", PROBLEMS_TOKEN: GITHUB_TOKEN }), undefined);
  assert.equal(asked, 0);
  const refused = await problemsOnGitHub({ PROBLEMS_REPOSITORY: REPOSITORY, PROBLEMS_TOKEN: GITHUB_TOKEN });
  assert.deepEqual(refused, { repository: REPOSITORY, error: "GitHub answered 401" });
  globalThis.fetch = async () => Response.json({ data: { repository: null } });
  assert.deepEqual(await problemsOnGitHub({ PROBLEMS_REPOSITORY: REPOSITORY, PROBLEMS_TOKEN: GITHUB_TOKEN }), {
    repository: REPOSITORY,
    error: "GitHub does not show this repository to the token",
  });
  globalThis.fetch = async () => {
    throw new TypeError("fetch failed");
  };
  const away = await problemsOnGitHub({ PROBLEMS_REPOSITORY: REPOSITORY, PROBLEMS_TOKEN: GITHUB_TOKEN });
  assert.deepEqual(away, { repository: REPOSITORY, error: "GitHub could not be reached" });
  const body = await data({ DB: new PagedD1(1), PROBLEMS_REPOSITORY: REPOSITORY, PROBLEMS_TOKEN: GITHUB_TOKEN }, null, NOW, 28);
  assert.doesNotMatch(body, new RegExp(GITHUB_TOKEN));
});

// MARK: The page's scripts

// The page's scripts are files of their own beside it (decision 198): the
// Worker writes each into the page, which comes whole, under its nonce.
const FOLDER = new URL("../dashboard/", import.meta.url);

test("the page comes whole, each of its scripts in the place of its element", () => {
  const files = readdirSync(FOLDER).filter((name) => name.endsWith(".page.js")).sort();
  assert.deepEqual(Object.keys(SCRIPTS).sort(), files, "every script beside the page is the Worker's");
  for (const file of files) {
    const source = readFileSync(new URL(file, FOLDER), "utf8");
    assert.equal(SCRIPTS[file], source, file);
    assert.ok(PAGE.includes(`">\n${source}</script>`), `${file} in the page`);
  }
  assert.doesNotMatch(PAGE, /<script\b[^>]*\ssrc=/, "no script the browser would ask for");
  const shell = readFileSync(new URL("index.html", FOLDER), "utf8");
  const named = [...shell.matchAll(/<script nonce="\{\{nonce\}\}" id="([a-z]+)" src="/g)].map(([, id]) => id);
  assert.deepEqual([...PAGE.matchAll(/<script nonce="\{\{nonce\}\}" id="([a-z]+)">/g)].map(([, id]) => id), named);
});

test("a script the page does not name, or one that would change where its element ends, stops the Worker", () => {
  const shell = '<p>Page</p>\n<script nonce="{{nonce}}" id="one" src="one.page.js"></script>\n';
  assert.equal(inlined(shell, { "one.page.js": "run();\n" }), '<p>Page</p>\n<script nonce="{{nonce}}" id="one">\nrun();\n</script>\n');
  // A source is written as it is, its $ too.
  assert.match(inlined(shell, { "one.page.js": "const cost = '$&$1';\n" }), /const cost = '\$&\$1';/);
  assert.throws(() => inlined(shell, {}), /names one\.page\.js/);
  assert.throws(() => inlined(shell, { "one.page.js": "run();\n", "two.page.js": "walk();\n" }), /does not name two\.page\.js/);
  assert.throws(() => inlined(shell + shell, { "one.page.js": "run();\n" }), /twice/);
  assert.throws(() => inlined(shell, { "one.page.js": 'h("</script>");\n' }), /where its element ends/);
  assert.throws(() => inlined(shell, { "one.page.js": "if (a <!-- b) run();\n" }), /where its element ends/);
  assert.throws(() => inlined(shell + '<script src="other.js"></script>', { "one.page.js": "run();\n" }), /not one of the dashboard's/);
});

// MARK: From the app to the page

// With Node's own SQLite, when it has one: the reports Cartouche makes go
// through the telemetry server into the database, and come out of the
// dashboard into the page's sums.
let sqlite;
try {
  sqlite = await import("node:sqlite");
} catch {
  sqlite = undefined;
}

function sqliteD1() {
  const db = new sqlite.DatabaseSync(":memory:");
  db.exec(SCHEMA_SQL);
  const run = (sql, args) => {
    const statement = db.prepare(sql);
    if (/^\s*SELECT/i.test(sql) || /\bRETURNING\b/i.test(sql)) {
      const rows = statement.all(...args).map((row) => ({ ...row }));
      return { results: rows, meta: { rows_read: rows.length, size_after: 65536 } };
    }
    statement.run(...args);
    return { results: [], meta: { size_after: 65536 } };
  };
  const bound = (sql, args) => ({
    sql,
    args,
    bind: (...more) => bound(sql, more),
    all: async () => run(sql, args),
    run: async () => run(sql, args),
    first: async (column) => {
      const row = run(sql, args).results[0] ?? null;
      return column ? (row?.[column] ?? null) : row;
    },
  });
  return {
    prepare: (sql) => bound(sql, []),
    async batch(statements) {
      return statements.map((statement) => run(statement.sql, statement.args));
    },
  };
}

test("from the app to the page, through the telemetry server and the dashboard", { skip: !sqlite && "Node has no node:sqlite" }, async () => {
  resetThrottle();
  const DB = sqliteD1();
  const sent = await telemetry.fetch(
    new Request("https://telemetry.example.workers.dev/v1/reports", {
      method: "POST",
      headers: { "content-type": "application/json", "cf-connecting-ip": "203.0.113.7" },
      body: JSON.stringify({ reports: APP_REPORTS }),
    }),
    { DB },
    {},
    NOW,
  );
  assert.deepEqual(await sent.json(), { accepted: 2, refused: 0 });
  const answer = await dashboard.fetch(get("/data"), { DB }, SIGNED_IN, NOW);
  assert.equal(answer.status, 200);
  const body = await answer.json();
  assert.equal(body.count, 2);
  assert.deepEqual(body.received, { today: 2, yesterday: 0, installsToday: 1 });
  assert.deepEqual(body.reports, APP_REPORTS.map(asRow).reverse());
  const model = M.build(body, CATALOG);
  assert.equal(model.games[0].name, "Mario Kart World");
  assert.equal(model.totals.sessions, 1);
  assert.equal(model.installs.count, 1);
});
