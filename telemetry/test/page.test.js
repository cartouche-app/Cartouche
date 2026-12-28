// Tests of the telemetry dashboard's page as a browser runs it: its
// scripts and styles under its nonce, each script compiled whole, and the
// page drawn in a stand-in for the browser, every section its menu jumps
// to, with its charts, from the sample data and from the reports Cartouche
// makes (app-reports.json).
//
//     node --import ./telemetry/test/text-modules.mjs --test telemetry/test/page.test.js

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import vm from "node:vm";

import { APP_REPORTS, CATALOG, M, PAGE, SCRIPTS, answer, asRow, eventOf, sessionOf } from "./page.mjs";

test("the page's scripts and styles run under its nonce only", () => {
  const tags = PAGE.match(/<(script|style)\b[^>]*>/gi);
  for (const tag of tags) {
    if (tag.includes('type="application/json"')) continue;
    assert.match(tag, /nonce="\{\{nonce\}\}"/, tag);
  }
  assert.doesNotMatch(PAGE, /\son[a-z]+="/, "no inline handler, which the policy would block");
  assert.doesNotMatch(PAGE, /<(script|link)\b[^>]*\b(src|href)="https?:/, "no script or style from elsewhere");
  assert.equal(PAGE.split('<script type="application/json" id="catalog">{}</script>').length - 1, 1, "one place for the catalog");
});

test("every script of the page compiles", () => {
  assert.deepEqual(SCRIPTS.map((script) => script.id), ["model", "arrivals", "summary", "sample", "blocks", "view"]);
  for (const script of SCRIPTS) {
    assert.doesNotThrow(() => new vm.Script(script.source, { filename: `${script.id}.page.js` }), script.id);
  }
});

// Just enough of a browser's page for the view (the last script) to draw
// every section, and the charts it draws at the next frame: nothing is laid
// out, and what the view writes is only read back by the tests below.
class StandInNode {
  constructor() {
    this.childNodes = [];
    this.parentNode = null;
  }
  get isConnected() {
    return this.parentNode !== null;
  }
  get textContent() {
    return this.childNodes.map((child) => child.textContent).join("");
  }
  set textContent(value) {
    this.replaceChildren(...(value === null || value === undefined || value === "" ? [] : [String(value)]));
  }
  append(...nodes) {
    for (const node of nodes) {
      const child = node instanceof StandInNode ? node : new StandInText(String(node));
      child.remove();
      child.parentNode = this;
      this.childNodes.push(child);
    }
  }
  replaceChildren(...nodes) {
    for (const child of this.childNodes) child.parentNode = null;
    this.childNodes = [];
    this.append(...nodes);
  }
  remove() {
    if (!this.parentNode) return;
    const siblings = this.parentNode.childNodes;
    siblings.splice(siblings.indexOf(this), 1);
    this.parentNode = null;
  }
  replaceWith(...nodes) {
    const parent = this.parentNode;
    if (!parent) return;
    const rest = parent.childNodes.slice(parent.childNodes.indexOf(this) + 1);
    for (const child of rest) child.remove();
    this.remove();
    parent.append(...nodes, ...rest);
  }
  // Every element below this one, in the page's order.
  *descendants() {
    for (const child of this.childNodes) {
      if (!(child instanceof StandInElement)) continue;
      yield child;
      yield* child.descendants();
    }
  }
}

class StandInText extends StandInNode {
  constructor(text) {
    super();
    this.text = text;
  }
  get textContent() {
    return this.text;
  }
}

class StandInElement extends StandInNode {
  constructor(tag) {
    super();
    this.tagName = tag.toUpperCase();
    this.attributes = new Map();
    this.dataset = {};
    this.hidden = false;
    this.className = "";
    this.listeners = [];
    const classes = new Set();
    this.classList = {
      add: (...names) => names.forEach((name) => classes.add(name)),
      remove: (...names) => names.forEach((name) => classes.delete(name)),
      contains: (name) => classes.has(name),
      toggle: (name, on = !classes.has(name)) => (on ? classes.add(name) : classes.delete(name), on),
    };
    this.style = { setProperty: (name, value) => (this.style[name] = String(value)) };
  }
  get id() {
    return this.getAttribute("id") ?? "";
  }
  get options() {
    return this.childNodes.filter((child) => child.tagName === "OPTION");
  }
  setAttribute(name, value) {
    this.attributes.set(name, String(value));
  }
  getAttribute(name) {
    return this.attributes.get(name) ?? null;
  }
  removeAttribute(name) {
    this.attributes.delete(name);
  }
  addEventListener(type, listener) {
    this.listeners.push({ type, listener });
  }
  getBoundingClientRect() {
    return { x: 0, y: 0, left: 0, top: 0, right: 0, bottom: 0, width: 0, height: 0 };
  }
}

/** The page's model and view run in a stand-in for the browser, on SEARCH
 * (?demo for the sample data) or on what /data answers: the page, its
 * controls, the line under them and what fills main, once the view has
 * read its data and drawn its charts. */
async function runPage({ search = "", answer: body = null, catalog = CATALOG } = {}) {
  const byId = new Map();
  const element = (id, tag = "div") => {
    const found = new StandInElement(tag);
    found.setAttribute("id", id);
    byId.set(id, found);
    return found;
  };
  element("catalog", "script").textContent = JSON.stringify(catalog);
  for (const key of ["game", "device", "version"]) element(`f-${key}`, "select").append(new StandInElement("option"));
  const range = [7, 28, 90, 365].map((days) => Object.assign(new StandInElement("button"), { dataset: { days: String(days) } }));
  const document = {
    documentElement: new StandInElement("html"),
    getElementById: (id) => byId.get(id) ?? element(id),
    querySelectorAll: (selector) => (selector === ".range button" ? range : []),
    createElement: (tag) => new StandInElement(tag),
    createElementNS: (namespace, tag) => new StandInElement(tag),
    createTextNode: (text) => new StandInText(String(text)),
  };
  const frames = [];
  const asked = [];
  const page = vm.createContext({
    document,
    Node: StandInNode,
    URLSearchParams,
    location: { search, hash: "", pathname: "/" },
    history: { replaceState: () => {} },
    innerWidth: 1280,
    addEventListener: () => {},
    scrollTo: () => {},
    requestAnimationFrame: (callback) => frames.push(callback),
    cancelAnimationFrame: () => {},
    fetch: async (url) => {
      asked.push(url);
      return { ok: true, status: 200, json: async () => JSON.parse(JSON.stringify(body)) };
    },
  });
  page.window = page;
  for (const script of SCRIPTS) vm.runInContext(script.source, page, { filename: `${script.id}.page.js` });
  // The data read, then the charts drawn at the frames that follow.
  await new Promise((resolve) => setImmediate(resolve));
  while (frames.length) frames.shift()();
  const main = document.getElementById("main");
  return {
    asked,
    document,
    state: document.getElementById("state").textContent,
    problem: document.getElementById("problem"),
    sections: main.childNodes.filter((child) => child.tagName === "SECTION").map((section) => section.id),
    main,
  };
}

// The sections the page's menu jumps to.
const JUMPS = [.../<nav class="jump"[\s\S]*?<\/nav>/.exec(PAGE)[0].matchAll(/href="#([a-z]+)"/g)].map(([, id]) => id);

test("the page draws every section of the sample data, and its charts", async () => {
  const page = await runPage({ search: "?demo" });
  assert.equal(page.problem.hidden, true, page.problem.textContent);
  assert.match(page.state, /^À jour à /);
  assert.deepEqual(page.asked, [], "the sample data asks the server nothing");
  assert.ok(JUMPS.length >= 16);
  for (const id of JUMPS) assert.ok(page.sections.includes(id), `the section ${id}`);
  const svgs = [...page.main.descendants()].filter((node) => node.tagName === "SVG");
  assert.ok(svgs.length > 0, "the charts drawn");
  // A lost GPU, in the crashes' table and among what needs a look.
  const text = page.main.textContent;
  assert.match(text, /Perte du GPU/);
  assert.match(text, /Super Mario Odyssey : perte du GPU/);
});

test("the page draws the reports Cartouche makes, as /data sends them", async () => {
  const page = await runPage({ answer: answer(APP_REPORTS.map(asRow).reverse()) });
  assert.equal(page.problem.hidden, true, page.problem.textContent);
  assert.match(page.state, /^À jour à /);
  assert.deepEqual(page.asked, ["/data?days=28"]);
  for (const id of JUMPS) assert.ok(page.sections.includes(id), `the section ${id}`);
  assert.match(page.main.textContent, /Mario Kart World/);
  assert.match(page.main.textContent, /Perte du GPU/);
});

test("a long table shows its first lines, and the others when asked", async () => {
  const games = Array.from({ length: 25 }, (_, index) => "01000000000" + String(index).padStart(2, "0") + "000");
  const page = await runPage({ answer: answer(games.map((game, index) => asRow(sessionOf(index + 1, { game })))) });
  const section = page.main.childNodes.find((child) => child.id === "jeux");
  const rows = () => [...section.descendants()].filter((node) => node.tagName === "TBODY").flatMap((body) => body.childNodes.filter((row) => row.tagName === "TR"));
  assert.equal(rows().length, 20);
  const more = [...section.descendants()].find((node) => node.tagName === "BUTTON" && node.textContent === "Voir les 5 autres jeux");
  assert.ok(more, section.textContent);
  const click = (button) => button.listeners.filter((item) => item.type === "click").forEach((item) => item.listener({ preventDefault() {} }));
  click(more);
  assert.equal(rows().length, 25);
  assert.equal(more.textContent, "Réduire");
  click(more);
  assert.equal(rows().length, 20);
});

test("past eight points to look at, the page shows the others when asked", async () => {
  const page = await runPage({
    answer: answer([
      eventOf(50, "app.opened", {}, { cartouche: "0.11.1" }),
      ...Array.from({ length: 9 }, (_, index) => [1, 2].map((n) => eventOf(n, "error", { origin: "storage", cause: "network", error: "NSPOSIXErrorDomain " + (50 + index) }, { cartouche: "0.11.2" }))).flat(),
    ].map(asRow)),
  });
  const points = () => [...page.main.descendants()].filter((node) => node.tagName === "OL" && node.className === "attention").flatMap((list) => list.childNodes.filter((item) => item.tagName === "LI"));
  assert.equal(points().length, 8);
  const more = [...page.main.descendants()].find((node) => node.tagName === "BUTTON" && node.textContent === "Voir l'autre point, moins répandu");
  assert.ok(more, "the button for the ninth");
  more.listeners.filter((item) => item.type === "click").forEach((item) => item.listener());
  assert.equal(points().length, 9);
});

test("a version Cartouche never published says so, and limits that read alike in GiB say their MiB", async () => {
  const catalog = { ...CATALOG, versions: ["0.11.1", "0.11.2"] };
  const page = await runPage({
    catalog,
    answer: answer([
      eventOf(1, "app.opened", {}, { cartouche: "0.11.2", memoryLimitMiB: 8192 }),
      eventOf(2, "app.opened", {}, { cartouche: "0.11.1", memoryLimitMiB: 8191 }),
      eventOf(3, "app.opened", {}, { cartouche: "7.4.2", memoryLimitMiB: 6143 }),
      eventOf(3, "app.updated", { from: "0.11.2", to: "7.4.2" }, { cartouche: "7.4.2", memoryLimitMiB: 6143 }),
    ].map(asRow)),
  });
  const section = (id) => page.main.childNodes.find((child) => child.id === id).textContent;
  // The newest is the newest published; the other says it never was.
  assert.match(section("versions"), /0\.11\.2la plus récente/);
  assert.match(section("versions"), /7\.4\.2non publiée/);
  assert.doesNotMatch(section("versions"), /7\.4\.2la plus récente/);
  assert.match(section("erreurs"), /D'abord celles que la 0\.11\.2, la version publiée la plus récente, envoie encore/);
  assert.match(section("appareils"), /7\.4\.2non publiée/);
  assert.match(section("appareils"), /Autres changements de version[^:]*: 0\.11\.2 → 7\.4\.2 \(1\)/);
  assert.doesNotMatch(section("appareils"), /Mises à jour :/);
  assert.match(section("renouvellements"), /0 mises à jour sur 0 copies/);
  assert.match(section("renouvellements"), /L'autre changement de version, [^.]* est dans Appareils et versions\./);
  // 8,192 and 8,191 MiB both read 8 GiB.
  assert.match(section("memoire"), /8\s192 Mio/);
  assert.match(section("memoire"), /8\s191 Mio/);
  assert.match(section("memoire"), /6 Gio/);
  // The filter of versions, each with its copies.
  const options = page.document.getElementById("f-version").options.slice(1).map((option) => option.textContent);
  assert.deepEqual(options, ["0.11.1 (1)", "0.11.2 (1)", "7.4.2 · non publiée (1)"]);
});

// The events the app tells, by README.md's table of them.
const README = readFileSync(new URL("../README.md", import.meta.url), "utf8");
const EVENT_NAMES = [.../\n\*\*An event\*\*[^\n]*\n\n((?:\|[^\n]*\n)+)/.exec(README)[1].matchAll(/^\| `([^`]+)` \|/gm)].map(([, name]) => name);

test("each event the app tells has its name in French, beside the app's own", async () => {
  for (const name of ["app.opened", "offer.shown", "error"]) assert.ok(EVENT_NAMES.includes(name), `${name} in README.md's table`);
  const page = await runPage({ answer: answer(EVENT_NAMES.map((name, index) => asRow(eventOf(index + 1, name)))) });
  const card = [...page.main.descendants()].find((node) => node.tagName === "ARTICLE" && node.textContent.startsWith("Événements de l'app"));
  const shown = [...card.descendants()].filter((node) => node.className === "name").map((node) => node.textContent);
  assert.equal(shown.length, EVENT_NAMES.length);
  // Without one, the page shows the app's own name alone.
  assert.deepEqual(shown.filter((name) => EVENT_NAMES.includes(name)), [], "events without a name in EVENTS (blocks.page.js)");
});

// What asks nothing of the player in Check my installation: a link that
// works, one with nothing to do yet, or one still being read.
const NOTHING_TO_SET_RIGHT = new Set([
  "certificateWorks", "certificateChecking", "appGroupWorks", "liveProcessThere", "pairingThere", "signedIn", "tunnelUp", "tunnelWorked",
  "localDevVPN", "memoryGranted", "memoryAfterSetup", "foldersReached", "foldersChecking", "noFolder", "roomEnough", "roomUnknown",
  "upToDate", "updatesChecking", "nightlyWorks", "nightlyToMake",
]);

test("each reason of Check my installation to set a link right is counted, and said in French", async () => {
  // The links and their reasons, by README.md's row of check.done.
  const row = /^\| `check\.done` \|.*$/m.exec(README)[0];
  for (const link of M.CHECK_LINKS) {
    const reasons = [...new RegExp("`" + link + "`[^(]*\\(([^)]*)\\)").exec(row)[1].matchAll(/`([^`]+)`/g)].map(([, reason]) => reason);
    const reports = reasons.flatMap((reason, index) => [1, 2, 3].map((n) => eventOf(index * 3 + n, "check.done", { [link]: reason, problems: 0, warnings: 0 })));
    const page = await runPage({ answer: answer(reports.map(asRow)) });
    const card = [...page.main.descendants()].find((node) => node.tagName === "ARTICLE" && node.textContent.startsWith("Vérifier mon installation"));
    // Each line's link and reason, as the page says them.
    const lines = [...card.descendants()].filter((node) => node.tagName === "TR").slice(1).map((line) => line.childNodes.slice(0, 2).map((cell) => cell.textContent));
    const wrong = reasons.filter((reason) => !NOTHING_TO_SET_RIGHT.has(reason));
    assert.ok(wrong.length > 0, link);
    assert.equal(lines.length, wrong.length, `${link}: ${wrong.join(", ")}, in CHECK_PROBLEMS or CHECK_WARNINGS (arrivals.page.js)`);
    // Without words, the page shows the app's own names.
    assert.deepEqual(lines.flat().filter((words) => words === link || reasons.includes(words)), [], "without words in blocks.page.js");
  }
});

test("each kind of file chosen for a game that is no IPA is said in French", async () => {
  // The kinds, as the app names them.
  const source = readFileSync(new URL("../../launcher/Sources/CartoucheImportedFile.swift", import.meta.url), "utf8");
  const kinds = [...source.matchAll(/^    case (\w+)$/gm)].map(([, kind]) => kind);
  assert.ok(kinds.length > 0);
  const reports = kinds.flatMap((kind) => [1, 2, 3].map((n) => eventOf(n, "error", { origin: "install", cause: "notAnIPA", kind }, { seq: 1 })));
  const page = await runPage({ answer: answer(reports.map(asRow)) });
  const card = [...page.main.descendants()].find((node) => node.tagName === "ARTICLE" && node.textContent.startsWith("Aux étapes mesurées"));
  const line = [...card.descendants()].find((node) => node.tagName === "TR" && node.textContent.startsWith("Fichier choisi qui n'est pas une IPA"));
  const said = [...line.descendants()].find((node) => node.tagName === "SMALL").textContent.split(", ");
  assert.equal(said.length, kinds.length);
  // Without words, the page shows the app's own names.
  assert.deepEqual(said.filter((words) => kinds.some((kind) => words.startsWith(kind))), [], "without words in CHOSEN_FILES (blocks.page.js)");
});

test("two games of the same name are told apart wherever the page names them", async () => {
  const [first, second] = ["0100F7E00C70E000", "04009570209F8000"];
  const catalog = { ...CATALOG, games: { ...CATALOG.games, [first]: ["Hogwarts Legacy", "co1"], [second]: ["Hogwarts Legacy", null] } };
  // The same address in the code of both: one crash, which names them.
  const end = { kind: "crash", signal: 11, pc: "main+0x8903c8", lr: "main+0x8903bc" };
  const page = await runPage({ catalog, answer: answer([first, second].map((game, index) => asRow(sessionOf(index + 1, { game, end })))) });
  const options = page.document.getElementById("f-game").options.slice(1).map((option) => option.textContent);
  assert.deepEqual(options, ["Hogwarts Legacy (1)", "Hogwarts Legacy (Switch\u00a02) (1)"]);
  const crashes = [...page.main.descendants()].find((node) => node.tagName === "ARTICLE" && node.textContent.startsWith("Plantages"));
  assert.match(crashes.textContent, /Hogwarts Legacy, Hogwarts Legacy \(Switch\s2\)/);
  const looks = [...page.main.descendants()].find((node) => node.tagName === "OL" && node.className === "attention");
  assert.match(looks.textContent, /dans le code du jeu, 2 fois : Hogwarts Legacy, Hogwarts Legacy \(Switch\s2\)/);
});

test("a page that cannot read its data says so, and draws nothing", async () => {
  const page = await runPage({ answer: { schema: 1 } });
  assert.equal(page.problem.hidden, false);
  assert.notEqual(page.problem.textContent, "");
  assert.deepEqual(page.sections, []);
});
