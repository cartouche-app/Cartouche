# The sources at source.cartouche.cloud

<https://source.cartouche.cloud/> is the address a player adds to their own SideStore to install Cartouche without a computer ([decision 147](../docs/decisions/147.md), [decision 155](../docs/decisions/155.md)). It answers with Cartouche's source for the player's SideStore, [`app/sidestore-player-source.json`](../app/sidestore-player-source.json): the source lists Cartouche alone, its IPA for the player's SideStore from this repository's releases, never a game.

It is also the second address of Cartouche's own updates, which Cartouche and its built-in SideStore ask when GitHub does not answer, as often in China ([decision 253](../docs/decisions/253.md)):

| Address | What it gives | Who asks it |
| --- | --- | --- |
| `/`, `/sidestore.json` | [`app/sidestore-player-source.json`](../app/sidestore-player-source.json) | the player's SideStore; and the copies of Cartouche installed from it, when `https://cartouche.cloud/sidestore.json` does not answer |
| `/updates.json` | [`app/sidestore-source.json`](../app/sidestore-source.json), the source the built-in SideStore reads | every other copy of Cartouche, when GitHub does not answer |
| `/releases/v<version>/<name>` | an IPA of a release of Cartouche: `Cartouche-<version>.ipa`, `-SideStore.ipa` or `-Own-Certificate.ipa` | those copies, for the version they install, when GitHub does not give it |

Nothing else is served: no other file of a release, and no address asked for. Whichever address gave them, Cartouche takes a version only with the signature of the project's key, and installs only the IPA that signature is for ([docs/update-signing.md](../docs/update-signing.md)).

## How it is served

- The [Showcase site](../.github/workflows/site.yml) workflow publishes the two files on GitHub Pages as <https://cartouche.cloud/sidestore.json> and <https://cartouche.cloud/updates.json>, beside the site, and again each time one changes on main, as merging the Release workflow's *Source* pull request changes both ([site/README.md](../site/README.md#publishing)). The first address is the one `app/config.env` writes into the IPA for the player's SideStore, where Cartouche's built-in SideStore reads its updates before it asks the Worker.
- A name under the domain cannot be the site's: GitHub Pages serves one domain for a repository. So [`worker.js`](worker.js), the Cloudflare Worker `cartouche-source`, answers at `source.cartouche.cloud` with each file as Pages has it, as JSON, kept five minutes in Cloudflare's cache: a new version reaches SideStore within minutes of the site's publication, and the Worker needs no deploy for it. When Pages does not give a source (an error, a page of GitHub's, half a file), SideStore gets a 502, never that page.
- An IPA is passed on as it comes from the release on GitHub, asked again each time and kept nowhere: there is nothing to add at a release. A version GitHub does not have is a 404, and any other answer of GitHub's a 502. Any other address is a 404, and any method but GET and HEAD a 405.
- The Showcase site workflow deploys the Worker after each publication, with [`deploy.sh`](deploy.sh), which calls Cloudflare's API with curl and jq, in the account that has the zone `cartouche.cloud`: a Worker's domain is in the account of its zone. It reads the zone and its account, uploads the Worker, with no binding and no logs kept and no `workers.dev` address, attaches `source.cartouche.cloud` to it when it is not yet, and reads what `https://source.cartouche.cloud/` answers, then `updates.json`, then the IPA of the newest version it lists, whose SHA-256 has to be the source's: it says so in the job's summary, and warns of the one that does not answer, which nobody else would see. Cloudflare makes the name's DNS record and its certificate itself, as for `build.cartouche.cloud`: the record is Cloudflare's, outside [`domain/records.json`](../domain/records.json), which the Domain workflow leaves alone ([domain/README.md](../domain/README.md)).

## The token

The deploy takes `CLOUDFLARE_WORKERS_TOKEN`, the account token *Cartouche Workers*, in the domain's account, with which the project's Workers are deployed ([domain/README.md](../domain/README.md#the-tokens)): it needs **Zone › Zone › Read**, **Account › Workers Scripts › Edit** and **Zone › Workers Routes › Edit**. While it has not these, each deploy warns with what to add, in **Manage account › Account API Tokens › Cartouche Workers › Edit**, and does not fail. It takes no other token: the copy of the Worker the first deploy left in the owner's own account (2026-11-24) is gone, and the deploy no longer reaches that account ([decision 206](../docs/decisions/206.md)).

## Working on it

```
node --test source/test/worker.test.js
python3 -m unittest discover -s source/test -v
CLOUDFLARE_WORKERS_TOKEN=... source/deploy.sh
```

CI runs both tests on every pull request (Showcase site), and the Full test pass with the site's.
