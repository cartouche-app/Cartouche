import { execFile } from "node:child_process";
import { mkdtemp, readFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { promisify } from "node:util";

// The licences of what the installer is built with, for its page of them
// (src/pages/Licences.tsx): the module "virtual:licences", which
// app/licences/collect.py gathers as the window is built, from the crates and
// the window's packages, for every computer the installer is made for, so
// that the page is the same on each (docs/decisions/271.md).

const MODULE = "virtual:licences";
const TARGETS = [
  "aarch64-apple-darwin",
  "x86_64-apple-darwin",
  "x86_64-pc-windows-msvc",
];
const here = import.meta.dirname;

/** What collect.py writes for the installer, a JSON text. Where it finds a
 * work without a licence it fails, with what to write, and so does the
 * window's build. */
const gathered = async () => {
  const folder = await mkdtemp(join(tmpdir(), "cartouche-licences-"));
  const file = join(folder, "licences.json");
  try {
    await promisify(execFile)(process.platform === "win32" ? "python" : "python3", [
      join(here, "..", "app", "licences", "collect.py"),
      ...["--app", "installer", "--npm", here],
      ...["--cargo", join(here, "src-tauri", "Cargo.toml")],
      ...TARGETS.flatMap((target) => ["--target", target]),
      ...["--out", file],
    ]);
    return await readFile(file, "utf8");
  } finally {
    await rm(folder, { recursive: true });
  }
};

export const licences = {
  name: "cartouche-licences",
  resolveId: (id) => (id === MODULE ? `\0${MODULE}` : null),
  load: async (id) =>
    id === `\0${MODULE}`
      ? // Read as JSON once the page opens, quicker than as a script this long.
        `export default JSON.parse(${JSON.stringify(await gathered())});`
      : null,
};
