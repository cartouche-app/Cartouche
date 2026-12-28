# CI failures, test by test

A job that runs and fails for a reason its pull request has nothing to do with is run again once ([AGENTS.md](../../AGENTS.md)). One at a time, such failures all look alike: a test that fails one run in five, as a player would meet a bug one time in five, looks like a busy Mac. The [CI failures](../workflows/ci-failures.yml) workflow counts them, so that a test that keeps failing is seen and fixed rather than run again.

Every Monday at 06:23 UTC it reads the runs of the seven days before with GitHub's API ([`report.py`](report.py)), and replaces the body of the issue **CI failures, test by test** with what it found, opening that issue the first time. The run keeps the same as JSON, every test and job included, for 90 days. From **Actions › CI failures › Run workflow**, it reads as many days as asked.

## What it reads

- Every run of the days read, of every workflow, but Dependabot's runs of the dependency graph, which test nothing, and the runs not ended.
- In each run that did not pass at its first try, or was run again: the jobs that failed, at each try. A run cancelled by a newer push says nothing of its tests: only its jobs that failed before it was are read.
- The UI tests' jobs, whatever their result: they try a failed test again by themselves ([`uitests.sh`](../../launcher/Gallery/uitests.sh)), and pass when it passes the second time.
- Each of those jobs' logs, for the tests that failed: XCTest's lines, Swift Testing's, the harness's list of the tests that failed ([`harness.sh`](../../launcher/Harness/harness.sh)), unittest's, cargo's and node's. At most 800 logs, the failed jobs' first.
- What GitHub does not answer, an error of its own (HTTP 5xx), a lost connection, or the workflow's token past its limit, which the repository's other workflows share, is asked again after 10 s, 30 s and 90 s, or once the token's limit is reset, 15 minutes at most; 20 minutes of waits in all. An answer that will not change, as a log GitHub no longer keeps, is not asked again.
- gh is told it may write the logs' colours, which it refuses otherwise (`--allow-escape-sequences`); a gh from before that refusal is asked without the flag.

## What it says

- **Tests that failed**: each test, the most often failed first, with how many times it then passed when tried again in the same job, where it failed (pull requests, main, the Full test pass), its jobs, and the newest one.
- **Jobs that failed without a failed test**: a build, a step that stopped, a step cut at its time limit, a log GitHub no longer keeps, by job and by the step that failed.
- **Runs run again**: each run with more than one try, and the jobs that failed before its last.
- **Runs GitHub did not list**, when there are any: each run whose jobs GitHub did not list even asked again, with what it said. The rest of the week is read all the same, and the run's log says each one in a warning.

A test near the top of the list, or one that fails on main or in the Full test pass, gets a fix and its test, as any other bug: not one more run.
