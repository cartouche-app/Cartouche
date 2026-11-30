# Coverage, measured with no threshold

How much of the code the tests run, in the summary of each run that runs them: the share of the lines run, folder by folder, then the files with the most lines no test runs. Many of the project's tests read the code as text, a file holds this line, a workflow names that step, rather than run it: they say the code is written as decided, not that it works. Coverage shows the code no test runs, and whether a test that runs it, in place of one that reads it, runs more; the update and the signature first (the project's audit of 29 November 2026, M3).

No threshold fails a run, and none is planned before the numbers have been read for a while: a threshold rewards the tests that run lines, not those that check what they do.

- **Swift**: `swift test --enable-code-coverage` for the launcher's tests ([App](../workflows/app.yml), `launcher/Sources`), the Mac app's ([Builder](../workflows/builder.yml), `builder/mac/Sources`) and the storage tests ([Storage](../workflows/storage.yml), the launcher's files the package links), then [`summary.py`](summary.py) on llvm-cov's export, which `swift test --show-codecov-path` names.
- **Python**: the *Python coverage* job of the [CI](../workflows/ci.yml) runs the Python tests of the server tools, the Builder's engine, the catalog's tools, the gallery's scripts, the domain and the site under [coverage.py](https://coverage.readthedocs.io/), pinned with its hashes in [`requirements.txt`](requirements.txt), which Dependabot watches; [`coveragerc`](coveragerc) leaves the tests themselves out.
- The harness and the UI tests, which run the launcher's code in the Simulator, are not measured: instrumented, the code runs slower on the CI's Macs, whose time the project counts, and the harness's tests have time limits.

summary.py never fails a run: a report it cannot read, or one with none of the code's files, is a warning. Its tests are [`test_summary.py`](test_summary.py), which also check that each workflow above measures what its tests run.
