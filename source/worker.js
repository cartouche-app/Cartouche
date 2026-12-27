// Cartouche's sources at https://source.cartouche.cloud/ (README.md).
//
// The bare address gives the source for the player's own SideStore, which a
// player adds there (docs/decisions/155.md): app/sidestore-player-source.json,
// which the Showcase site workflow publishes on GitHub Pages as https://
// cartouche.cloud/sidestore.json, again each time it changes on main. This
// Worker answers with that file as Pages has it, kept a few minutes in
// Cloudflare's cache: nothing to deploy when the source changes.
//
// It is also the second address of Cartouche's own updates, which Cartouche
// and its built-in SideStore ask when GitHub does not answer, as in China
// (docs/decisions/253.md): /updates.json gives the source the built-in
// SideStore reads, app/sidestore-source.json, published and kept the same
// way, and /releases/v<version>/<name> the IPAs of the project's releases,
// as GitHub has them. Cartouche checks each version's signature, and the
// SHA-256 of the IPA, wherever they came from (docs/update-signing.md).
//
// Nothing else is served: no other file of the releases, and no address
// asked for.

export const SOURCE = "https://cartouche.cloud/sidestore.json";
export const UPDATES = "https://cartouche.cloud/updates.json";
export const HOST = "source.cartouche.cloud";
// How long Cloudflare and SideStore may keep a source, in seconds: a new
// version reaches them within minutes of the site's publication.
export const CACHE_SECONDS = 300;
// The addresses that give a source, and the file of the site each gives: the
// bare host, which a player types, and each file's own name.
export const SOURCES = new Map([["/", SOURCE], ["/sidestore.json", SOURCE], ["/updates.json", UPDATES]]);
// Where the project publishes its releases (app/repository.env).
export const RELEASES = "https://github.com/cartouche-app/Cartouche/releases/download";
// One of the IPAs of a version of Cartouche, as the Release workflow names
// them (CartoucheRelease.ipaName), under the tag of that version.
const RELEASE = /^\/releases\/(v([0-9]+\.[0-9]+\.[0-9]+)\/Cartouche-\2(?:-SideStore|-Own-Certificate)?\.ipa)$/;

const TEXT = { "Content-Type": "text/plain; charset=utf-8", "X-Content-Type-Options": "nosniff" };

function text(status, body, headers = {}) {
  return new Response(body, { status, headers: { ...TEXT, ...headers } });
}

/** What the site or GitHub does not give right now: an error no cache keeps, never their page in its place. */
function unreachable(what) {
  return text(502, `${what} cannot be read right now: try again in a few minutes.\n`, { "Cache-Control": "no-store" });
}

/** Whether TEXT reads as a source SideStore takes: an object, with a list of apps. */
export function isSource(body) {
  try {
    const value = JSON.parse(body);
    return value !== null && typeof value === "object" && !Array.isArray(value) && Array.isArray(value.apps);
  } catch {
    return false;
  }
}

/** The answer of URL, asked with FETCHER, or null when none came. */
async function ask(fetcher, url, init) {
  try {
    return await fetcher(url, init);
  } catch {
    return null;
  }
}

// What Cloudflare keeps of the site's answers: a source, never an error of
// Pages', which the next request asks again.
const CACHED = { cacheEverything: true, cacheTtlByStatus: { "200-299": CACHE_SECONDS, "300-599": -1 } };

/** The source at ADDRESS, a file of the site, as METHOD asks it. */
async function source(address, method, fetcher) {
  const upstream = await ask(fetcher, address, { cf: CACHED });
  const body = upstream && upstream.ok ? await upstream.text() : null;
  if (body === null || !isSource(body)) {
    // Never a page of GitHub's, or half a file, in SideStore's place.
    return unreachable("The source");
  }
  return new Response(method === "HEAD" ? null : body, {
    status: 200,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": `public, max-age=${CACHE_SECONDS}`,
      "Access-Control-Allow-Origin": "*",
      "X-Content-Type-Options": "nosniff",
    },
  });
}

/** The file FILE of the releases, "v<version>/<name>", as GitHub has it and as it comes, as METHOD asks it. */
async function release(file, method, fetcher) {
  // GitHub sends on to an address signed for a GET alone, for a few minutes:
  // asked again each time, and never with HEAD.
  const upstream = await ask(fetcher, `${RELEASES}/${file}`, { cache: "no-store", redirect: "follow" });
  if (upstream && upstream.status === 404) {
    await upstream.body?.cancel();
    return text(404, "No such version of Cartouche.\n");
  }
  if (!upstream || upstream.status !== 200) {
    await upstream?.body?.cancel();
    return unreachable("This version of Cartouche");
  }
  const headers = new Headers({
    "Content-Type": "application/octet-stream",
    "Content-Disposition": `attachment; filename="${file.slice(file.indexOf("/") + 1)}"`,
    "Cache-Control": "no-store",
    "X-Content-Type-Options": "nosniff",
  });
  const length = upstream.headers.get("Content-Length");
  if (length) headers.set("Content-Length", length);
  if (method === "HEAD") {
    await upstream.body?.cancel();
    return new Response(null, { status: 200, headers });
  }
  return new Response(upstream.body, { status: 200, headers });
}

/** The answer to REQUEST, with FETCHER in place of the runtime's fetch in the tests. */
export async function handle(request, fetcher = fetch) {
  const url = new URL(request.url);
  if (request.method !== "GET" && request.method !== "HEAD") {
    return text(405, "Only GET and HEAD.\n", { Allow: "GET, HEAD" });
  }
  if (SOURCES.has(url.pathname)) return source(SOURCES.get(url.pathname), request.method, fetcher);
  const file = RELEASE.exec(url.pathname)?.[1];
  if (file) return release(file, request.method, fetcher);
  return text(404, `Cartouche's source for SideStore is at https://${HOST}/\n`);
}

export default {
  fetch(request) {
    return handle(request);
  },
};
