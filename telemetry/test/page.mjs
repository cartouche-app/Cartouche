// What the tests of the dashboard's page share (model.test.js, page.test.js
// and, from the app to the page, dashboard.test.js): the page as the Worker
// serves it, its scripts, its model run here as the browser runs it, and the
// reports Cartouche makes (app-reports.json) as /data sends them.

import { readFileSync } from "node:fs";
import vm from "node:vm";

import { PAGE, REPORT, SESSION } from "../dashboard/worker.js";

export { PAGE };

export const NOW = Date.UTC(2026, 10, 10, 9, 30);
export const TODAY = "2026-11-10";
export const APP_REPORTS = JSON.parse(readFileSync(new URL("./app-reports.json", import.meta.url), "utf8")).reports;
export const BUILDER_REPORTS = JSON.parse(readFileSync(new URL("./builder-reports.json", import.meta.url), "utf8")).reports;

// The page's scripts, but the catalog's JSON, in their order. A browser
// parses a script whole before it runs any of it: one error, such as a name
// declared twice, and none of it runs, which left the page without a section
// from 15 November.
export const SCRIPTS = [...PAGE.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script\b[^>]*>/gi)]
  .filter(([, attributes]) => !attributes.includes('type="application/json"'))
  .map(([, attributes, source]) => ({ id: /\bid="([^"]+)"/.exec(attributes)?.[1] ?? "?", source }));

// The page's model, its first four scripts, run as the browser runs them,
// here.
export const MODEL_SCRIPTS = ["model", "arrivals", "summary", "sample"];
for (const script of SCRIPTS.filter((script) => MODEL_SCRIPTS.includes(script.id))) {
  vm.runInThisContext(script.source, { filename: `${script.id}.page.js` });
}
export const M = globalThis.CartoucheModel;

// A report as the server keeps it, as a row of /data: what the page query
// makes of it on SQLite (test_dashboard.py).
export function asRow(report) {
  const item = { ...report, install: report.install.slice(0, 8), day: TODAY };
  if (report.kind === "session") {
    const at = (path) => path.split(".").reduce((value, key) => (value && typeof value === "object" ? value[key] : undefined), report);
    for (const path of SESSION) item[path] = path === "session" ? report.session.slice(0, 8) : at(path);
  }
  return M.compact({ report: REPORT, session: SESSION }, item);
}
export function answer(rows, extra = {}) {
  return { schema: 1, today: TODAY, from: "2026-10-14", days: 28, columns: { report: REPORT, session: SESSION }, count: rows.length, reports: rows, ...extra };
}
export const CATALOG = {
  games: { "0400C3F00006E000": ["Mario Kart World", "co9abc"], "0100000000010000": ["Super Mario Odyssey", "co1mxf"] },
  aliases: { "0400C3F00006F000": "0400C3F00006E000" },
  devices: { "iPhone19,4": ["A20 Pro", 12] },
};

// Reports of copies of their own, number N (the server keeps the first 8
// characters of an install and of a session).
let serial = 0;
export const copy = (n) => `${String(n).padStart(8, "0")}-0000-4000-8000-000000000000`;
export function sessionOf(n, fields = {}) {
  serial += 1;
  const [session] = APP_REPORTS;
  return { ...session, install: copy(n), session: `${String(serial).padStart(8, "0")}-1111-4000-8000-000000000000`, seq: serial, end: undefined, ...fields };
}
export function eventOf(n, name, fields = {}, extra = {}) {
  serial += 1;
  const [, event] = APP_REPORTS;
  return { ...event, install: copy(n), seq: serial, name, game: undefined, fields, ...extra };
}
