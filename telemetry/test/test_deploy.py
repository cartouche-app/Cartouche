"""Checks telemetry/deploy.sh against a stand-in for Cloudflare's API.

- It deploys in the account of the zone cartouche.cloud, with the Workers'
  token (decision 158, decision 206). The first deploy creates the D1 database in the EU
  jurisdiction, applies schema.sql to it, uploads worker.js with the
  database bound as DB and no logs, attaches telemetry.cartouche.cloud to
  it, with no workers.dev address of its own, and sets its daily run;
- a deploy again uses the same database, domain and subdomain; a domain
  another Worker has stops it;
- a database of that name in another jurisdiction stops the deploy;
- while the token may not deploy the telemetry, the deploy warns with what
  to add to it, and does not fail; any other refusal fails it with
  Cloudflare's words;
- without the Workers' token, the deploy does nothing, even with the
  domain's, which may change the zone's records alone;
- with the problems' token, the Worker has it and the private repository
  to file problems in, by the name GitHub gives it now when it moved to
  another owner, never one GitHub says is public, and the token is never
  printed; the workflow names the organization's repository;
- it says the day that token ends, as GitHub gives it, and warns with what
  to do in its last thirty days;
- with a Twitch application's ID and secret, the server has them to find on
  IGDB the covers of the games Cartouche does not know, never the dashboard,
  and neither is printed; without them, the deploy says so;
- the dashboard goes with them: its Worker, its page and the page's scripts
  as they are, with the catalog's names, covers and chips in the page's
  place for them, and nothing in a name that could close it, and the
  versions of Cartouche published, by their notes in app/releases, without
  which it does not go; the same
  database and problems' repository, no logs, its workers.dev address, on
  the account's workers.dev subdomain, created when it has none, and no
  daily run; an Access application's team and audience when they are
  given; and the job's summary says where it is;
- the deploy reads what both addresses answer: the server its name, the
  dashboard its closed page or Access's sign-in; a server behind Access,
  which the iPhones could no longer send to, fails the deploy and says
  where to take it out.

The stand-in (standin.py) runs the SQL it is sent on SQLite, as D1 would.

Run from the repository root: python3 -m unittest discover -s telemetry/test -v
"""

import json
import re
import shutil
import subprocess
import tempfile
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path

from standin import ACCOUNT, GITHUB_TOKEN, PREFIX, TOKEN, ZONE_ID, Cloudflare, environment, serve

HERE = Path(__file__).resolve().parent
DEPLOY = HERE.parent / "deploy.sh"
WORKER = HERE.parent / "worker.js"
DASHBOARD_WORKER = HERE.parent / "dashboard" / "worker.js"
DASHBOARD_PAGE = HERE.parent / "dashboard" / "index.html"
# The page's scripts, which its Worker writes into it (dashboard/worker.js).
DASHBOARD_SCRIPTS = sorted((HERE.parent / "dashboard").glob("*.page.js"))
CATALOG = HERE.parent.parent / "catalog"
RELEASES = HERE.parent.parent / "app" / "releases"
PLACEHOLDER = '<script type="application/json" id="catalog">{}</script>'
CATALOG_ELEMENT = re.compile(r'<script type="application/json" id="catalog">(.*?)</script>', re.S)
AUD = "4714c1358e65fe4b408ad6d432a5f878f08194bdb4752441fd56faefa9b2b6f2"
HOST = "telemetry.cartouche.cloud"


@unittest.skipUnless(shutil.which("curl") and shutil.which("jq"), "the deploy needs curl and jq")
class DeployTest(unittest.TestCase):
    def setUp(self):
        self.cloudflare = Cloudflare()
        self.server = serve(self.cloudflare)
        self.addCleanup(self.cloudflare.sql.close)
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)

    def deploy(self, script=DEPLOY, **secrets):
        return subprocess.run(["bash", str(script)], env=environment(self.server, **{"TELEMETRY_CHECK_TRIES": "0", **secrets}),
                              capture_output=True, text=True, timeout=60)

    def deploy_with_secrets(self):
        return self.deploy(CLOUDFLARE_WORKERS_TOKEN=TOKEN)

    def test_without_the_workers_token_it_does_nothing_even_with_the_domains(self):
        result = self.deploy(CLOUDFLARE_DOMAIN_TOKEN=TOKEN)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("No CLOUDFLARE_WORKERS_TOKEN: the telemetry server is not deployed", result.stdout)
        self.assertEqual(self.cloudflare.calls, [])

    def test_the_first_deploy_sets_everything_up(self):
        result = self.deploy_with_secrets()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(f"The zone cartouche.cloud is in the account {ACCOUNT}", result.stdout)
        # Nothing in the account the telemetry started in.
        self.assertEqual((self.cloudflare.former.scripts, self.cloudflare.former.databases), ({}, []))
        self.assertEqual(len(self.cloudflare.databases), 1)
        database = self.cloudflare.databases[0]
        self.assertEqual((database["name"], database["jurisdiction"]), ("cartouche-telemetry", "eu"))
        tables = {row[0] for row in self.cloudflare.sql.execute("SELECT name FROM sqlite_master WHERE type = 'table'")}
        self.assertEqual(tables, {"reports", "daily", "days", "problems", "lookups"})
        self.assertNotIn("--", self.cloudflare.last_sql)
        script = self.cloudflare.scripts["cartouche-telemetry"]
        self.assertEqual(script["metadata"]["main_module"], "worker.js")
        self.assertEqual(script["metadata"]["bindings"], [{"type": "d1", "name": "DB", "id": database["uuid"]}])
        self.assertEqual(script["metadata"]["observability"], {"enabled": False})
        self.assertRegex(script["metadata"]["compatibility_date"], r"^\d{4}-\d{2}-\d{2}$")
        self.assertEqual(script["module type"], "application/javascript+module")
        self.assertEqual(script["module"], WORKER.read_bytes())
        self.assertRegex(self.cloudflare.subdomain, r"^cartouche-[0-9a-f]{8}$")
        self.assertEqual(self.cloudflare.domains, [
            {"id": "domain-0", "hostname": HOST, "service": "cartouche-telemetry", "zone_id": ZONE_ID}])
        self.assertEqual(self.cloudflare.enabled, {
            "cartouche-telemetry": {"enabled": False, "previews_enabled": False},
            "cartouche-dashboard": {"enabled": True, "previews_enabled": False},
        })
        self.assertEqual(self.cloudflare.schedules, {"cartouche-telemetry": [{"cron": "17 3 * * *"}]})
        self.assertNotIn(TOKEN, result.stdout + result.stderr)

    def test_a_deploy_again_keeps_the_database_and_the_subdomain(self):
        self.assertEqual(self.deploy_with_secrets().returncode, 0)
        subdomain = self.cloudflare.subdomain
        self.cloudflare.sql.execute("INSERT INTO reports (id, kind, install, day, body) VALUES ('a', 'event', 'i', 'd', '{}')")
        result = self.deploy_with_secrets()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(self.cloudflare.databases), 1)
        self.assertEqual(self.cloudflare.subdomain, subdomain)
        self.assertEqual(self.cloudflare.calls.count(("PUT", f"{PREFIX}/workers/subdomain")), 1)
        self.assertEqual(self.cloudflare.calls.count(("PUT", f"{PREFIX}/workers/domains")), 1)
        self.assertEqual(len(self.cloudflare.domains), 1)
        self.assertEqual(self.cloudflare.sql.execute("SELECT count(*) FROM reports").fetchone()[0], 1)
        self.assertIn(f"{HOST} is the server's domain", result.stdout)

    def test_a_domain_another_worker_has_stops_the_deploy(self):
        self.cloudflare.domains.append({"id": "d0", "hostname": HOST, "service": "something-else", "zone_id": ZONE_ID})
        result = self.deploy_with_secrets()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("is the domain of the Worker something-else", result.stderr)
        self.assertNotIn("cartouche-dashboard", self.cloudflare.scripts)

    def test_a_database_outside_the_eu_stops_the_deploy(self):
        self.cloudflare.databases.append({"uuid": "d1-us", "name": "cartouche-telemetry", "jurisdiction": "us"})
        result = self.deploy_with_secrets()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("not eu", result.stderr)
        self.assertEqual(self.cloudflare.scripts, {})

    def test_while_the_token_may_not_deploy_it_warns_with_what_to_add_and_does_not_fail(self):
        with tempfile.TemporaryDirectory() as folder:
            summary = Path(folder) / "summary.md"
            result = self.deploy(CLOUDFLARE_WORKERS_TOKEN="another-token", GITHUB_STEP_SUMMARY=str(summary))
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("add Account › D1 › Edit", summary.read_text())
        self.assertIn("::warning::The token Cartouche Workers may not deploy the telemetry yet (GET /zones?name=cartouche.cloud)",
                      result.stdout)
        self.assertIn("Cartouche Workers › Edit: add Account › D1 › Edit", result.stdout)
        self.assertEqual(self.cloudflare.databases, [])
        self.assertNotIn("another-token", result.stdout + result.stderr)

    def test_any_other_refusal_stops_the_deploy_with_cloudflares_words(self):
        self.cloudflare.refusals[("PUT", "/workers/scripts/cartouche-telemetry")] = (
            400, {"success": False, "errors": [{"code": 10021, "message": "Uncaught SyntaxError"}]})
        result = self.deploy_with_secrets()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Cloudflare refused PUT /workers/scripts/cartouche-telemetry", result.stderr)
        self.assertIn("10021: Uncaught SyntaxError", result.stderr)
        self.assertEqual(self.cloudflare.domains, [])

    def deploy_with_problems(self, repository="cartouche-app/cartouche-reports", token=GITHUB_TOKEN, summary=None):
        github = f"http://127.0.0.1:{self.server.server_port}/github"
        return self.deploy(CLOUDFLARE_WORKERS_TOKEN=TOKEN, GITHUB_API_URL=github,
                           CARTOUCHE_REPORTS_TOKEN=token, CARTOUCHE_REPORTS_REPOSITORY=repository,
                           **({"GITHUB_STEP_SUMMARY": str(summary)} if summary else {}))

    def bindings(self):
        return self.cloudflare.scripts["cartouche-telemetry"]["metadata"]["bindings"]

    def test_the_worker_files_problems_in_the_private_repository(self):
        self.cloudflare.repositories["cartouche-app/cartouche-reports"] = True
        result = self.deploy_with_problems()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.bindings()[1:], [
            {"type": "plain_text", "name": "PROBLEMS_REPOSITORY", "text": "cartouche-app/cartouche-reports"},
            {"type": "secret_text", "name": "PROBLEMS_TOKEN", "text": GITHUB_TOKEN},
        ])
        self.assertIn("Problems: players' problems go to cartouche-app/cartouche-reports, a private repository\n", result.stdout)
        self.assertNotIn(GITHUB_TOKEN, result.stdout + result.stderr)
        self.assertEqual(self.cloudflare.scripts["cartouche-dashboard"]["metadata"]["bindings"], self.bindings())

    def test_a_repository_moved_to_the_organization_is_bound_at_its_new_name(self):
        # Ad's account gave cartouche-reports to the organization: a variable
        # left at the old name still files the problems where they are.
        self.cloudflare.repositories["cartouche-app/cartouche-reports"] = True
        self.cloudflare.moved["clabeuhtegrite/cartouche-reports"] = "cartouche-app/cartouche-reports"
        result = self.deploy_with_problems(repository="clabeuhtegrite/cartouche-reports")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.bindings()[1:], [
            {"type": "plain_text", "name": "PROBLEMS_REPOSITORY", "text": "cartouche-app/cartouche-reports"},
            {"type": "secret_text", "name": "PROBLEMS_TOKEN", "text": GITHUB_TOKEN},
        ])
        self.assertIn("go to cartouche-app/cartouche-reports, a private repository "
                      "(GitHub moved it from clabeuhtegrite/cartouche-reports)", result.stdout)
        self.assertEqual(self.dashboard()["metadata"]["bindings"], self.bindings())
        self.assertNotIn(GITHUB_TOKEN, result.stdout + result.stderr)

    def test_the_workflow_files_problems_in_the_organizations_repository(self):
        workflow = (HERE.parents[1] / ".github/workflows/telemetry.yml").read_text()
        self.assertIn("CARTOUCHE_REPORTS_REPOSITORY: ${{ vars.CARTOUCHE_REPORTS_REPOSITORY || 'cartouche-app/cartouche-reports' }}",
                      workflow)
        self.assertNotIn("clabeuhtegrite/cartouche-reports", workflow)

    def test_a_token_github_refuses_still_goes_to_the_worker(self):
        result = self.deploy_with_problems(token="github_pat_expired")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual([binding["name"] for binding in self.bindings()], ["DB", "PROBLEMS_REPOSITORY", "PROBLEMS_TOKEN"])
        self.assertIn("::warning::Problems: the token cannot read cartouche-app/cartouche-reports", result.stdout)
        self.assertNotIn("github_pat_expired", result.stdout + result.stderr)

    def test_it_says_the_day_the_problems_token_ends_and_warns_in_its_last_thirty(self):
        self.cloudflare.repositories["cartouche-app/cartouche-reports"] = True
        self.cloudflare.moved["clabeuhtegrite/cartouche-reports"] = "cartouche-app/cartouche-reports"

        def deployed(days):
            """What a deploy says, its output and its summary, with a token
            that ends in so many days; None for one that has no end."""
            end = None if days is None else datetime.now(timezone.utc) + timedelta(days=days)
            self.cloudflare.token_ends = end and end.strftime("%Y-%m-%d %H:%M:%S UTC")
            with tempfile.TemporaryDirectory() as folder:
                summary = Path(folder) / "summary.md"
                result = self.deploy_with_problems(repository="clabeuhtegrite/cartouche-reports", summary=summary)
                self.assertEqual(result.returncode, 0, result.stderr)
                return end and end.strftime("%Y-%m-%d"), result.stdout, summary.read_text()

        words = "The token the server files them with, CARTOUCHE_REPORTS_TOKEN, ends on "
        day, output, summary = deployed(200)
        self.assertIn(f"\n{words}{day}.\n", output)
        self.assertIn(f"(GitHub moved it from clabeuhtegrite/cartouche-reports). {words}{day}.\n", summary)
        day, output, summary = deployed(20)
        self.assertIn(f"\n::warning::{words}{day}. Before that day, regenerate it on GitHub", output)
        self.assertIn(f"{words}{day}. Before that day, regenerate it on GitHub", summary)
        _, output, summary = deployed(None)
        self.assertNotIn(words, output + summary)

    def test_a_public_repository_gets_no_problem(self):
        self.cloudflare.repositories["cartouche-app/Cartouche"] = False
        result = self.deploy_with_problems(repository="cartouche-app/Cartouche")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual([binding["name"] for binding in self.bindings()], ["DB"])
        self.assertIn("::error::Problems: cartouche-app/Cartouche is public", result.stdout)

    def test_the_server_alone_asks_igdb(self):
        with tempfile.TemporaryDirectory() as folder:
            summary = Path(folder) / "summary.md"
            result = self.deploy(CLOUDFLARE_WORKERS_TOKEN=TOKEN, GITHUB_STEP_SUMMARY=str(summary),
                                 IGDB_CLIENT_ID="igdb-client-id", IGDB_CLIENT_SECRET="igdb-client-secret")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("IGDB: the server finds on IGDB the covers of the games Cartouche does not know", summary.read_text())
        self.assertEqual(self.bindings()[1:], [
            {"type": "secret_text", "name": "IGDB_CLIENT_ID", "text": "igdb-client-id"},
            {"type": "secret_text", "name": "IGDB_CLIENT_SECRET", "text": "igdb-client-secret"},
        ])
        self.assertEqual([binding["name"] for binding in self.dashboard()["metadata"]["bindings"]], ["DB"])
        self.assertNotIn("igdb-client-secret", result.stdout + result.stderr)
        self.assertNotIn("igdb-client-id", result.stdout + result.stderr)
        # Without them, the deploy says what the server cannot do.
        result = self.deploy_with_secrets()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("::warning::IGDB: there is no IGDB_CLIENT_ID or IGDB_CLIENT_SECRET", result.stdout)
        self.assertEqual([binding["name"] for binding in self.bindings()], ["DB"])

    def dashboard(self):
        return self.cloudflare.scripts["cartouche-dashboard"]

    def test_the_dashboard_goes_with_its_page_and_the_catalog(self):
        result = self.deploy_with_secrets()
        self.assertEqual(result.returncode, 0, result.stderr)
        metadata = self.dashboard()["metadata"]
        self.assertEqual(metadata["main_module"], "worker.js")
        self.assertEqual(metadata["bindings"], [{"type": "d1", "name": "DB", "id": self.cloudflare.databases[0]["uuid"]}])
        self.assertEqual(metadata["observability"], {"enabled": False})
        self.assertEqual(metadata["compatibility_date"], self.cloudflare.scripts["cartouche-telemetry"]["metadata"]["compatibility_date"])
        modules = self.dashboard()["modules"]
        self.assertTrue(DASHBOARD_SCRIPTS)
        self.assertEqual(sorted(modules), sorted(["index.html", "worker.js", *(script.name for script in DASHBOARD_SCRIPTS)]))
        self.assertEqual(modules["worker.js"], ("application/javascript+module", DASHBOARD_WORKER.read_bytes()))
        for script in DASHBOARD_SCRIPTS:
            self.assertEqual(modules[script.name], ("text/plain", script.read_bytes()), script.name)
        kind, page = modules["index.html"]
        self.assertEqual(kind, "text/plain")
        page = page.decode()
        element = CATALOG_ELEMENT.search(page)
        self.assertEqual(page.replace(element.group(0), PLACEHOLDER), DASHBOARD_PAGE.read_text(encoding="utf-8"))
        catalog = json.loads(element.group(1))
        covers = {cover["titleId"]: cover["cover"] for cover in json.loads((CATALOG / "covers.json").read_text())["covers"]}
        for game in json.loads((CATALOG / "nxnative.json").read_text())["games"]:
            self.assertEqual(catalog["games"][game["titleId"]], [game["name"], covers.get(game["titleId"])])
            for variant in game.get("variants", []):
                self.assertEqual(catalog["aliases"][variant["titleId"]], game["titleId"])
        for device in json.loads((CATALOG / "devices.json").read_text())["devices"]:
            self.assertEqual(catalog["devices"][device["identifier"]], [device["chip"], device["memoryGB"]])
        # The versions published, by their notes in English, the oldest first:
        # never a translation's, nor the README's.
        published = sorted((notes.stem for notes in RELEASES.glob("*.md") if re.fullmatch(r"\d+\.\d+\.\d+", notes.stem)),
                           key=lambda version: [int(part) for part in version.split(".")])
        self.assertIn("0.23.0", published)
        self.assertEqual(catalog["versions"], published)
        self.assertIn(f"https://cartouche-dashboard.{self.cloudflare.subdomain}.workers.dev", result.stdout)
        self.assertIn("opens behind Cloudflare Access only", result.stdout)

    def copy_of_the_repository(self, root):
        """What the deploy reads, in ROOT: telemetry/, the catalog's files
        and the versions' notes."""
        shutil.copytree(HERE.parent, root / "telemetry", ignore=shutil.ignore_patterns("__pycache__", "test"))
        shutil.copytree(RELEASES, root / "app" / "releases")
        (root / "catalog").mkdir()
        for file in ("nxnative.json", "covers.json", "devices.json"):
            shutil.copy(CATALOG / file, root / "catalog" / file)

    def test_without_the_notes_of_a_version_the_dashboard_does_not_go(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            self.copy_of_the_repository(root)
            # Translations and the README are not a version's notes.
            for notes in (root / "app" / "releases").glob("*.md"):
                if re.fullmatch(r"\d+\.\d+\.\d+", notes.stem):
                    notes.unlink()
            result = self.deploy(root / "telemetry" / "deploy.sh", CLOUDFLARE_WORKERS_TOKEN=TOKEN)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("app/releases has the notes of no version", result.stderr)
        self.assertNotIn("cartouche-dashboard", self.cloudflare.scripts)

    def test_a_name_in_the_catalog_cannot_close_the_catalogs_element(self):
        name = "</script><script>alert(1)</script> & <!-- co"
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            self.copy_of_the_repository(root)
            games = json.loads((CATALOG / "nxnative.json").read_text())
            games["games"][0]["name"] = name
            (root / "catalog" / "nxnative.json").write_text(json.dumps(games))
            result = self.deploy(root / "telemetry" / "deploy.sh", CLOUDFLARE_WORKERS_TOKEN=TOKEN)
        self.assertEqual(result.returncode, 0, result.stderr)
        page = self.dashboard()["modules"]["index.html"][1].decode()
        self.assertEqual(page.count("</script>"), DASHBOARD_PAGE.read_text(encoding="utf-8").count("</script>"))
        self.assertNotIn("<!--", CATALOG_ELEMENT.search(page).group(1))
        self.assertEqual(json.loads(CATALOG_ELEMENT.search(page).group(1))["games"][games["games"][0]["titleId"]][0], name)

    def test_the_dashboard_reads_the_tokens_of_an_access_application_given_to_it(self):
        result = self.deploy(CLOUDFLARE_WORKERS_TOKEN=TOKEN,
                             CLOUDFLARE_ACCESS_TEAM="cartouche", CLOUDFLARE_ACCESS_AUD=AUD)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.dashboard()["metadata"]["bindings"][1:], [
            {"type": "plain_text", "name": "ACCESS_TEAM_DOMAIN", "text": "cartouche"},
            {"type": "plain_text", "name": "ACCESS_AUD", "text": AUD},
        ])
        self.assertEqual([binding["name"] for binding in self.bindings()], ["DB"])

    def test_the_jobs_summary_says_where_the_dashboard_is(self):
        with tempfile.TemporaryDirectory() as folder:
            summary = Path(folder) / "summary.md"
            result = self.deploy(CLOUDFLARE_WORKERS_TOKEN=TOKEN, GITHUB_STEP_SUMMARY=str(summary))
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn(f"Dashboard: the dashboard is at https://cartouche-dashboard.{self.cloudflare.subdomain}.workers.dev",
                          summary.read_text())

    def checked(self):
        """A deploy that asks each Worker's address once, with its summary."""
        with tempfile.TemporaryDirectory() as folder:
            summary = Path(folder) / "summary.md"
            result = self.deploy(CLOUDFLARE_WORKERS_TOKEN=TOKEN, TELEMETRY_CHECK_TRIES="1",
                                 GITHUB_STEP_SUMMARY=str(summary))
            return result, summary.read_text() if summary.exists() else ""

    def test_the_deploy_reads_what_both_addresses_answer(self):
        result, summary = self.checked()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(f"The telemetry server answers at https://{HOST}\n", result.stdout)
        self.assertIn(f"`CARTOUCHE_TELEMETRY_URL=https://{HOST}` in app/config.env", summary)
        self.assertIn("closed until Cloudflare Access protects it", result.stdout)
        self.assertNotIn("::error::", result.stdout)
        self.cloudflare.behind_access("cartouche-dashboard")
        result, summary = self.checked()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Dashboard: the dashboard is at", result.stdout)
        self.assertIn("behind Cloudflare Access.", summary)

    def test_a_server_behind_access_fails_the_deploy(self):
        self.cloudflare.behind_access("cartouche-telemetry")
        self.cloudflare.behind_access("cartouche-dashboard")
        result, summary = self.checked()
        self.assertEqual(result.returncode, 1)
        self.assertIn("::error::Cloudflare Access protects the telemetry server", result.stdout)
        self.assertIn(f"take {HOST} out of it in Zero Trust › Access › Applications", result.stdout)
        self.assertIn("Workers & Pages › cartouche-telemetry › Access", result.stdout)
        self.assertIn("**Cloudflare Access protects the telemetry server", summary)
        # Both Workers went up all the same.
        self.assertEqual(set(self.cloudflare.scripts), {"cartouche-telemetry", "cartouche-dashboard"})

    def test_without_the_secrets_nothing_happens(self):
        result = self.deploy()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("not deployed", result.stdout)
        self.assertEqual(self.cloudflare.calls, [])


if __name__ == "__main__":
    unittest.main()
