# Jobs GitHub never started

When GitHub has no Mac to give, it cancels a job it never started, 15 minutes or more after the job asked for one. No test ran, and the run is red all the same: its jobs are asked for again until they run ([decision 263](../../docs/decisions/263.md)). The [Jobs never started workflow](../workflows/never-started.yml) does it by itself ([decision 265](../../docs/decisions/265.md)).

It follows every workflow that asks for Macs but Release: App, Builder, Installer, Launcher harness, Launcher screens, Storage and the Full test pass. Each time a run of one of them ends red, on a pull request, on main or on a branch, [`ask_again.py`](ask_again.py) reads it, and says in the summary of its own run what it found and why. When every job that did not pass is one GitHub never started, a second job has GitHub run them again. That try ends in the same place: the run is asked for again until its jobs have run, or until GitHub refuses, after 50 times.

It leaves a run as it is, for whoever follows it, when:

- a job ran and failed beside the ones that never started: its log is to be read, and GitHub runs again every job that did not pass, or none;
- a job was stopped by a newer run or by someone, which GitHub does not write the same way on the job;
- a newer run of its workflow is on its branch: on most of these workflows, an older one started again would stop it;
- its pull request is closed, or was pushed to since;
- someone started it by hand on main, the Full test pass apart: the Builder and the Installer publish from there. A run of Release is never read.

From **Actions › Jobs never started › Run workflow**, it looks at one run, given by the number its address ends with; with **Only say…** ticked, it only says what it would do. So does the script, on any computer where `gh` is signed in: `python3 .github/never-started/ask_again.py RUN --repository cartouche-app/cartouche`.

GitHub starts the workflow whoever started the run, a pull request from a fork included, with main's token. So it runs main's files alone, takes from the run its number and how it ended, and only its second job, which checks nothing out, can write: it runs a run again, and can do nothing to the code.

Tests, in the CI's Workflow audit: `python3 -m unittest discover -s .github/never-started -v` (the workflow's own tests need PyYAML). They hold the list of the workflows followed to those that ask for a Mac.
