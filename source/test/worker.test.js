// Tests of the source's Worker (source/worker.js), with a stand-in for the
// site that serves the sources, and for GitHub, which has the releases.
//
//     node --test source/test/worker.test.js

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import worker, { CACHE_SECONDS, HOST, RELEASES, SOURCE, UPDATES, handle, isSource } from "../worker.js";

const read = (path) => readFileSync(new URL(`../../${path}`, import.meta.url), "utf-8");
const FILE = read("app/sidestore-player-source.json");
// The source the built-in SideStore reads, at the second address.
const BUILT_IN = read("app/sidestore-source.json");

/** A stand-in for GitHub Pages that answers STATUS and BODY, and notes what it was asked. */
function site(status = 200, body = FILE) {
  const asked = [];
  const fetcher = async (url, init) => {
    asked.push({ url, init });
    return new Response(body, { status, headers: { "Content-Type": "application/json" } });
  };
  return { asked, fetcher };
}

/** A stand-in for GitHub's releases that answers STATUS and BODY, as its storage does once it has sent on to it. */
function releases(status = 200, body = "an IPA") {
  const asked = [];
  const fetcher = async (url, init) => {
    asked.push({ url, init });
    return new Response(body, {
      status,
      headers: {
        "Content-Type": "application/octet-stream",
        "Content-Length": String(body.length),
        "Content-Disposition": "attachment; filename=Cartouche-0.25.0.ipa",
        "X-Storage-Request": "of GitHub's own",
      },
    });
  };
  return { asked, fetcher };
}

const request = (path = "/", method = "GET") => new Request(`https://${HOST}${path}`, { method });
const IPA = "/releases/v0.25.0/Cartouche-0.25.0.ipa";

test("the bare address gives the source, as the site publishes it", async () => {
  const { asked, fetcher } = site();
  const answer = await handle(request("/"), fetcher);
  assert.equal(answer.status, 200);
  assert.equal(answer.headers.get("Content-Type"), "application/json; charset=utf-8");
  assert.equal(answer.headers.get("Cache-Control"), `public, max-age=${CACHE_SECONDS}`);
  assert.equal(await answer.text(), FILE);
  assert.deepEqual(asked.map((one) => one.url), ["https://cartouche.cloud/sidestore.json"]);
  // Kept in Cloudflare's cache for a few minutes, so that the site is asked
  // seldom; an error of the site's is not.
  assert.deepEqual(asked[0].init.cf, { cacheEverything: true, cacheTtlByStatus: { "200-299": CACHE_SECONDS, "300-599": -1 } });
});

test("the file's own name gives it too, and HEAD its headers alone", async () => {
  assert.equal(await (await handle(request("/sidestore.json"), site().fetcher)).text(), FILE);
  const head = await handle(request("/", "HEAD"), site().fetcher);
  assert.equal(head.status, 200);
  assert.equal(head.headers.get("Content-Type"), "application/json; charset=utf-8");
  assert.equal(await head.text(), "");
});

test("updates.json gives the source the built-in SideStore reads, as the site publishes it", async () => {
  const { asked, fetcher } = site(200, BUILT_IN);
  const answer = await handle(request("/updates.json"), fetcher);
  assert.equal(answer.status, 200);
  assert.equal(answer.headers.get("Content-Type"), "application/json; charset=utf-8");
  assert.equal(await answer.text(), BUILT_IN);
  assert.deepEqual(asked.map((one) => one.url), ["https://cartouche.cloud/updates.json"]);
  assert.deepEqual(asked[0].init.cf, { cacheEverything: true, cacheTtlByStatus: { "200-299": CACHE_SECONDS, "300-599": -1 } });
});

test("nothing else is served, and nothing is asked of the site for it", async () => {
  for (const path of ["/index.html", "/sidestore", "/apps.json", "/../sidestore.json.bak", "/.env", "/updates", "/covers.json"]) {
    const { asked, fetcher } = site();
    const answer = await handle(request(path), fetcher);
    assert.equal(answer.status, 404, path);
    assert.match(await answer.text(), /https:\/\/source\.cartouche\.cloud\//);
    assert.equal(asked.length, 0, path);
  }
  for (const method of ["POST", "PUT", "DELETE"]) {
    for (const path of ["/", "/updates.json", IPA]) {
      const { asked, fetcher } = site();
      const answer = await handle(request(path, method), fetcher);
      assert.equal(answer.status, 405, method);
      assert.equal(answer.headers.get("Allow"), "GET, HEAD");
      assert.equal(asked.length, 0, path);
    }
  }
});

test("when the site does not give a source, SideStore gets an error, never the page in its place", async () => {
  const cases = [
    site(404, "<!doctype html><title>404</title>"),
    site(200, "<!doctype html><title>Cartouche</title>"),
    site(200, FILE.slice(0, 40)),
    site(200, "[]"),
    site(503, FILE),
    { fetcher: async () => { throw new TypeError("network"); } },
  ];
  for (const { fetcher } of cases) {
    for (const path of ["/", "/updates.json"]) {
      const answer = await handle(request(path), fetcher);
      assert.equal(answer.status, 502);
      assert.equal(answer.headers.get("Cache-Control"), "no-store");
      assert.match(answer.headers.get("Content-Type"), /^text\/plain/);
    }
  }
});

test("the sources the repository keeps read as ones", () => {
  assert.ok(isSource(FILE));
  assert.ok(isSource(BUILT_IN));
  assert.ok(!isSource("{}"));
  assert.ok(!isSource("null"));
  assert.equal(SOURCE, "https://cartouche.cloud/sidestore.json");
  assert.equal(UPDATES, "https://cartouche.cloud/updates.json");
});

test("a version's IPA is GitHub's file, under its own name", async () => {
  const { asked, fetcher } = releases();
  const answer = await handle(request(IPA), fetcher);
  assert.equal(answer.status, 200);
  assert.equal(await answer.text(), "an IPA");
  assert.deepEqual(asked, [{
    url: "https://github.com/cartouche-app/Cartouche/releases/download/v0.25.0/Cartouche-0.25.0.ipa",
    init: { cache: "no-store", redirect: "follow" },
  }]);
  assert.deepEqual(Object.fromEntries(answer.headers), {
    "cache-control": "no-store",
    "content-disposition": 'attachment; filename="Cartouche-0.25.0.ipa"',
    "content-length": "6",
    "content-type": "application/octet-stream",
    "x-content-type-options": "nosniff",
  });
});

test("the IPA goes on as it comes, whatever its size", async () => {
  let feed;
  const body = new ReadableStream({ start(controller) { feed = controller; } });
  const answer = await handle(request(IPA), async () => new Response(body, { status: 200 }));
  const reader = answer.body.getReader();
  const bytes = (words) => new TextEncoder().encode(words);
  feed.enqueue(bytes("the start"));
  // The first part is here while GitHub still has the rest.
  assert.deepEqual((await reader.read()).value, bytes("the start"));
  feed.enqueue(bytes(", the end"));
  feed.close();
  assert.deepEqual((await reader.read()).value, bytes(", the end"));
  assert.ok((await reader.read()).done);
});

test("HEAD gives an IPA's headers alone, GitHub asked for the file as its signed address wants it", async () => {
  let cancelled = false;
  const body = new ReadableStream({ cancel() { cancelled = true; } });
  let init;
  const answer = await handle(request(IPA, "HEAD"), async (url, options) => {
    init = options;
    return new Response(body, { status: 200, headers: { "Content-Length": "32525189" } });
  });
  assert.equal(answer.status, 200);
  assert.equal(answer.headers.get("Content-Length"), "32525189");
  assert.equal(answer.body, null);
  assert.equal(init.method, undefined);
  assert.ok(cancelled, "the file is not downloaded for its headers");
});

test("every IPA the sources list is at the second address, under the same tag and name", async () => {
  let seen = 0;
  for (const text of [FILE, BUILT_IN]) {
    for (const version of JSON.parse(text).apps.flatMap((app) => app.versions)) {
      for (const url of [version.downloadURL, version.ownCertificateDownloadURL].filter(Boolean)) {
        const file = url.split("/releases/download/")[1];
        const { asked, fetcher } = releases();
        const answer = await handle(request(`/releases/${file}`), fetcher);
        assert.equal(answer.status, 200, url);
        assert.deepEqual(asked.map((one) => one.url), [`${RELEASES}/${file}`]);
        seen += 1;
      }
    }
  }
  assert.ok(seen > 0);
});

test("no other file of the releases, nor of GitHub's, is served", async () => {
  const paths = [
    "/releases/", "/releases/v0.25.0/", "/releases/latest/Cartouche-0.25.0.ipa",
    // Another version's file under a tag, another program's, no IPA.
    "/releases/v0.25.0/Cartouche-0.24.0.ipa",
    "/releases/v0.25.0/Cartouche-0.25.0-Builder.ipa",
    "/releases/v0.25.0/Cartouche-0.25.0.ipa.sig",
    "/releases/v0.25.0/Cartouche-0.25.0.zip",
    "/releases/mac-v0.16.0/Cartouche-0.16.0.dmg",
    "/releases/v0.25/Cartouche-0.25.ipa",
    "/releases/v0.25.0/../../../someone/else/releases/download/v0.25.0/Cartouche-0.25.0.ipa",
    "/releases/v0.25.0/Cartouche-0.25.0.ipa/more",
    "/releases/v0.25.0%2FCartouche-0.25.0.ipa",
    "//releases/v0.25.0/Cartouche-0.25.0.ipa",
    "/https://github.com/cartouche-app/Cartouche/releases/download/v0.25.0/Cartouche-0.25.0.ipa",
  ];
  for (const path of paths) {
    const { asked, fetcher } = releases();
    const answer = await handle(request(path), fetcher);
    assert.equal(answer.status, 404, path);
    assert.equal(asked.length, 0, path);
  }
  // What follows the address changes nothing of what GitHub is asked.
  const { asked, fetcher } = releases();
  assert.equal((await handle(request(`${IPA}?from=elsewhere`), fetcher)).status, 200);
  assert.deepEqual(asked.map((one) => one.url), [`${RELEASES}/v0.25.0/Cartouche-0.25.0.ipa`]);
});

test("a version GitHub does not have is a 404, and an answer that is not the file an error, never the file", async () => {
  const none = await handle(request(IPA), releases(404, "Not Found").fetcher);
  assert.equal(none.status, 404);
  assert.match(none.headers.get("Content-Type"), /^text\/plain/);
  const cases = [
    releases(403, "<Error>the signed address is over</Error>"),
    releases(500, "Unicorn!"),
    releases(206, "a part"),
    { fetcher: async () => { throw new TypeError("network"); } },
  ];
  for (const method of ["GET", "HEAD"]) {
    for (const { fetcher } of cases) {
      const answer = await handle(request(IPA, method), fetcher);
      assert.equal(answer.status, 502);
      assert.equal(answer.headers.get("Cache-Control"), "no-store");
      assert.match(answer.headers.get("Content-Type"), /^text\/plain/);
      assert.match(await answer.text(), /cannot be read right now/);
    }
  }
});

test("the releases are the project's repository's, as app/repository.env names it", () => {
  const repository = /^CARTOUCHE_REPOSITORY=(.+)$/m.exec(read("app/repository.env"))[1];
  assert.equal(RELEASES, `https://github.com/${repository}/releases/download`);
});

test("the runtime's entry point answers through handle", async () => {
  const original = globalThis.fetch;
  globalThis.fetch = site().fetcher;
  try {
    const answer = await worker.fetch(request("/"));
    assert.equal(await answer.text(), FILE);
  } finally {
    globalThis.fetch = original;
  }
});
