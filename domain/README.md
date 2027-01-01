# cartouche.cloud

Cartouche's domain. The owner registered it at OVH on 2026-11-16 and handed it to the project on 2026-11-17; its zone is at Cloudflare, in the owner's account, whose name servers OVH gives for it. [`records.json`](records.json) holds the records the project keeps in the zone, each with why it is there, and the [Domain](../.github/workflows/domain.yml) workflow keeps the zone as the file says, from main ([decision 128](../docs/decisions/128.md)). The records of the mail that `contact@cartouche.cloud` receives are Email Routing's, Cloudflare's own ([below](#mail)).

| Name | Records | What for |
| --- | --- | --- |
| `cartouche.cloud` | A and AAAA, GitHub Pages' four addresses of each | The showcase site, [`site/`](../site/), on GitHub Pages |
| `www.cartouche.cloud` | CNAME `cartouche-app.github.io` | `www`, which GitHub Pages sends on to `cartouche.cloud` |
| `_github-pages-challenge-cartouche-app.cartouche.cloud` | TXT | GitHub's verification of the domain for the organization `cartouche-app` |
| `cartouche.cloud` | TXT `google-site-verification=…` | Google Search Console's verification of the domain for the owner, which covers the site and the documentation ([below](#search-engines)) |
| `_dmarc.cartouche.cloud` | TXT `v=DMARC1; p=reject; …` | No server sends mail as `cartouche.cloud`: mail servers refuse mail that claims to come from it, unless SPF or DKIM vouches for it |
| `cartouche.cloud` | CAA `0 issue`, for `letsencrypt.org`, `pki.goog; cansignhttpexchanges=yes` and `ssl.com` | Only the authorities GitHub Pages and Cloudflare get their certificates from may certify a name of the zone ([below](#certificates)) |

## The site

GitHub Pages serves the site, as it did at `cartouche-app.github.io/Cartouche`, and the records point the domain to it as [GitHub's guide](https://docs.github.com/en/pages/configuring-a-custom-domain-for-your-github-pages-site/managing-a-custom-domain-for-your-github-pages-site) says: its four A and four AAAA addresses at the apex, `www` to the organization's default domain, without the repository's name. Every record is *DNS only*, the grey cloud of Cloudflare's dashboard: Cloudflare answers with GitHub's addresses and stands in front of nothing, so that GitHub Pages sees its own addresses, gets the site's certificate from Let's Encrypt and serves the site over HTTPS. Behind Cloudflare's proxy, it would get none. Nothing else stands at the apex either, since another A, AAAA or CNAME record there would stop the certificate too, and the zone has no wildcard, which GitHub warns would let anyone's site on GitHub Pages take a name of the zone. The tests check all three.

The site's half is [`site/CNAME`](../site/CNAME), the domain, which the Showcase site workflow publishes beside the page each time: GitHub Pages reads it to serve the site there and to send its old address, `cartouche-app.github.io/Cartouche`, on to it, page by page ([site/README.md](../site/README.md#publishing)). It came once these records answered: published before them, it would have sent the old address to a name that answered nothing, and resolvers would have kept that empty answer for the zone's half hour.

GitHub can also verify the domain for the organization: then no repository but the organization's can serve a site on `cartouche.cloud` or a name right under it, even if Cartouche's site ever stopped while the records still point to GitHub Pages. The organization's owner added the domain in the organization's **Settings › Pages › Add a domain**, which showed a TXT record, `_github-pages-challenge-cartouche-app.cartouche.cloud`, now in the file (2026-11-17); once it answers, the owner clicks **Verify** there. It must then stay, or the verification lapses.

## Search engines

The owner added the domain to [Google Search Console](https://search.google.com/search-console) as a *Domain* property, which covers every name of the zone, `cartouche.cloud` and `docs.cartouche.cloud` alike, with the owner's Google account (2026-11-26). Search Console showed a TXT record at the apex, `google-site-verification=…`, now in the file; once it answers, the owner clicks **Verify** there, then gives Search Console the site's and the documentation's sitemaps, `https://cartouche.cloud/sitemap.xml` and `https://docs.cartouche.cloud/sitemap-index.xml`. The record must then stay, or the verification lapses. It is a TXT record, not an SPF one, so it stands beside Email Routing's at the apex ([Mail](#mail)).

## Names Cloudflare keeps

A Worker's custom domain has a DNS record Cloudflare makes and keeps itself, outside the file, which the Domain workflow leaves alone: `source.cartouche.cloud`, the source for the player's SideStore and the second address of Cartouche's updates, which the Showcase site workflow attaches to the Worker `cartouche-source` with the token *Cartouche Workers* ([below](#the-tokens), [source/README.md](../source/README.md)), `docs.cartouche.cloud`, the documentation for players, which the Documentation workflow attaches to the Worker `cartouche-docs` with the same token ([docs-site/README.md](../docs-site/README.md)), `telemetry.cartouche.cloud`, the telemetry's server, which the Telemetry workflow attaches to the Worker `cartouche-telemetry` with it too ([telemetry/README.md](../telemetry/README.md)), and `build.cartouche.cloud`, Cartouche Cloud's.

## HTTPS only

Two settings of the zone hold for every name Cloudflare stands in front of, those above among them, since 2026-12-22, by the owner's choice: [Always Use HTTPS](https://developers.cloudflare.com/ssl/edge-certificates/additional-options/always-use-https/), on, sends a request made over HTTP to the same address over HTTPS, and [Minimum TLS Version](https://developers.cloudflare.com/ssl/edge-certificates/additional-options/minimum-tls/) is 1.2. Until then these names answered over HTTP too, unencrypted. They are in Cloudflare's dashboard, under **SSL/TLS › [Edge Certificates](https://dash.cloudflare.com/?to=/:account/:zone/ssl-tls/edge-certificates)**: they are not records, so the file does not hold them, and no workflow changes them. While the first one holds, `curl -sI http://docs.cartouche.cloud/` answers `301` and the address over HTTPS.

The site is not behind Cloudflare ([above](#the-site)): GitHub Pages sends HTTP on to HTTPS there itself, by **Enforce HTTPS** in the repository's **Settings › Pages**.

## No audience measurement

[Web Analytics](https://developers.cloudflare.com/web-analytics/), Cloudflare's measure of the visits of a site it stands in front of, is off for the zone since 2027-01-01, by the owner's choice. Until then Cloudflare added its script to the pages of `docs.cartouche.cloud` and `build.cartouche.cloud` on their way to the reader. Their Content Security Policies, there since each site began, let no script of another site run: browsers refused it and nothing was sent, but it stood in the source of the documentation, which says that it measures nothing, and of Cartouche Cloud, which says that it has no tracker. This too is a setting in Cloudflare's dashboard, under **[Web Analytics](https://dash.cloudflare.com/?to=/:account/web-analytics) › Manage site**, and not a record: the file does not hold it, and no workflow changes it. While it is off, `curl -s https://docs.cartouche.cloud/ | grep -c cloudflareinsights` answers `0`.

## Certificates

Any certificate authority could certify a name of the zone until its CAA records said which may: an authority they do not name now refuses to, whoever asks ([RFC 8659](https://www.rfc-editor.org/rfc/rfc8659)). They stand at the apex, and hold for every name under it:

- `letsencrypt.org`, Let's Encrypt, which certifies the site for GitHub Pages ([GitHub's guide](https://docs.github.com/en/pages/configuring-a-custom-domain-for-your-github-pages-site/troubleshooting-custom-domains-and-github-pages#https-errors)), and some of the names Cloudflare serves;
- `pki.goog; cansignhttpexchanges=yes` and `ssl.com`, Google Trust Services and SSL.com, the two other authorities [Cloudflare gets its certificates from](https://developers.cloudflare.com/ssl/reference/certificate-authorities/), for `source`, `docs`, `telemetry` and `build`.

Once the zone has a CAA record, Cloudflare adds its own for its authorities, which its dashboard does not show and the Domain workflow leaves alone ([Cloudflare's guide](https://developers.cloudflare.com/ssl/edge-certificates/caa-records/)); the file names them anyway, so that a certificate Cloudflare does not cover with its own still renews. Its name servers answer its own record for one of its authorities in place of the file's: the file writes each one as Cloudflare does, `pki.goog` with its `cansignhttpexchanges=yes`, or public resolvers would never answer the file's, and the Domain workflow would wait for them in vain. There is no `issuewild` record: the `issue` records hold for wildcard names too, and Cloudflare's certificate covers `*.cartouche.cloud`.

A service that gets its certificate from another authority needs that authority's record in the file first: without it, the authority refuses the certificate, at its first issue or at its next renewal.

## Mail

`contact@cartouche.cloud` is forwarded to the owner's mailbox by Cloudflare's [Email Routing](https://developers.cloudflare.com/email-service/configuration/domains/), which the owner set up in the dashboard, under **Compute › Email Service › Email Routing** (2026-11-17, [decision 130](../docs/decisions/130.md)). Its records are its own, locked there, and not in the file: three MX records at the apex, `route1`, `route2` and `route3.mx.cloudflare.net`, with priorities Cloudflare picks; an SPF record at the apex, `v=spf1 include:_spf.mx.cloudflare.net ~all`, so that mail servers take the mail it forwards; and its DKIM key, `cf2024-1._domainkey.cartouche.cloud`. The Domain workflow leaves them as they are and lists them in its summary.

So the file has no SPF record: a name has one, or mail servers take none of them, and the script stops before changing anything if one of the file's would stand beside another. It keeps the DMARC record, since no server sends mail as the domain: mail that claims to come from `cartouche.cloud` is refused, unless SPF or DKIM vouches for it. The addresses and where they forward stay in the owner's Cloudflare account.

## Changing a record

A change is a pull request on `records.json`: the CI's **Domain** job checks the file and the script ([`tests/`](tests/)), and once the change is on main, the Domain workflow applies it. In one batch, which Cloudflare runs in a single transaction, it adds the file's records that the zone lacks, gives its own records the comment, TTL and proxy status the file says, and deletes those of its own that the file no longer has. Its own are the records whose comment starts with `domain/records.json: `, followed by the file's `why`. A record of the zone without that mark, made in the dashboard, by Email Routing or for a Worker's custom domain, stays as it is, and the run's summary lists it; a record of the file that is the same as one of them, by type, name and content, takes it over. Where a record of the file could not stand beside one of them, a CNAME beside any record of its name or an SPF record beside another, the run stops before changing anything. The summary then says what public resolvers answer, and the run fails if one of them still misses a record of the file after a quarter of an hour.

Run it from the Actions tab with **plan** to see what it would change, without changing anything. Do not change the project's records in the dashboard: the next run puts the file's back.

```
python3 -m unittest discover -s domain/tests -v
CLOUDFLARE_DOMAIN_TOKEN=... python3 domain/sync.py domain/records.json --plan
python3 domain/sync.py domain/records.json --resolve
```

## The tokens

Each workflow that reaches Cloudflare takes the token of its use alone ([decision 206](../docs/decisions/206.md)): an account token of Cloudflare's, in the account of the zone, with **Zone Resources › Specific zone › cartouche.cloud**, which the owner makes in **Manage account › Account API Tokens › Create Token** from its template below, and keeps as a secret of the repository's environment `cloudflare`, which main alone reaches.

| Secret | Token | Permissions | Workflows |
| --- | --- | --- | --- |
| `CLOUDFLARE_DOMAIN_TOKEN` | *Cartouche domain* ([template](https://dash.cloudflare.com/?to=/:account/api-tokens&permissionGroupKeys=%5B%7B%22key%22%3A%22dns%22%2C%22type%22%3A%22edit%22%7D%2C%7B%22key%22%3A%22zone%22%2C%22type%22%3A%22read%22%7D%5D&name=Cartouche%20domain)) | **Zone › DNS › Edit**, **Zone › Zone › Read** | [Domain](../.github/workflows/domain.yml): the zone's records |
| `CLOUDFLARE_WORKERS_TOKEN` | *Cartouche Workers* ([template](https://dash.cloudflare.com/?to=/:account/api-tokens&permissionGroupKeys=%5B%7B%22key%22%3A%22workers_scripts%22%2C%22type%22%3A%22edit%22%7D%2C%7B%22key%22%3A%22workers_routes%22%2C%22type%22%3A%22edit%22%7D%2C%7B%22key%22%3A%22zone%22%2C%22type%22%3A%22read%22%7D%2C%7B%22key%22%3A%22d1%22%2C%22type%22%3A%22edit%22%7D%5D&name=Cartouche%20Workers)) | **Account › Workers Scripts › Edit**, **Zone › Workers Routes › Edit**, **Zone › Zone › Read**, **Account › D1 › Edit** | [Documentation](../.github/workflows/docs.yml), [Showcase site](../.github/workflows/site.yml), [Telemetry](../.github/workflows/telemetry.yml), [Telemetry move](../.github/workflows/telemetry-move.yml): the Workers `cartouche-docs`, `cartouche-source`, `cartouche-telemetry` and `cartouche-dashboard`, their domains, and the telemetry's database |
| `CLOUDFLARE_D1_READ_TOKEN` | *Cartouche D1 read* ([template](https://dash.cloudflare.com/?to=/:account/api-tokens&permissionGroupKeys=%5B%7B%22key%22%3A%22d1%22%2C%22type%22%3A%22read%22%7D%2C%7B%22key%22%3A%22zone%22%2C%22type%22%3A%22read%22%7D%5D&name=Cartouche%20D1%20read)) | **Account › D1 › Read**, **Zone › Zone › Read** | [Game measurements](../.github/workflows/measurements.yml), [nxnative page](../.github/workflows/nxnative.yml), [nxnative-nobc page](../.github/workflows/nobc.yml), [Crashing versions](../.github/workflows/crashing.yml), [Telemetry export](../.github/workflows/telemetry-export.yml): a reading of the telemetry's database |

**Zone › Zone › Read** lets each find the zone, and so the account. A Worker's custom domain takes **Zone › Workers Routes › Edit** on its zone, and no permission on its DNS records, which Cloudflare makes itself ([above](#names-cloudflare-keeps)). Cloudflare grants Workers Scripts and D1 on the whole account, not on one Worker or one database: *Cartouche Workers* reaches every Worker of the account, and *Cartouche D1 read* reads every database of it. Without its token, a workflow changes nothing and says so; while a token lacks a permission, the deploys warn with what to add to it, in **Manage account › Account API Tokens › *the token* › Edit**, which keeps the token's value. A token is never written anywhere else, and the owner revokes it in **Manage account › Account API tokens**. No token of the owner's own account is kept: the telemetry's relay there runs without one ([telemetry/README.md](../telemetry/README.md#the-move)).

## What stays with the owner

The registration, at OVH: the domain is registered until 2027-11-16, and its name servers there are Cloudflare's two for the zone. DNSSEC, since 2026-11-17: Cloudflare signs the zone, and the owner gave OVH its DS record, which OVH passes on to the `.cloud` registry. Email Routing, in the owner's Cloudflare account ([Mail](#mail)), and the zone's two settings of HTTPS there ([HTTPS only](#https-only)).
