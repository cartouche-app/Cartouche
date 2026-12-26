# Research: the tests on a simulator that starts less of iOS

Research only, never merged: taken out before the branch's pull request.

A harness test failed on GitHub's Macs, by chance, as the console let the keyboard go: 25.6 s of the main thread on 24 December. The simulator's own log, kept with the results of a job that fails, shows why: RunningBoard starts the simulator's programs one after the other, a widget of News held it 37.9 s, and the keyboard's program waited behind. In the eight logs kept, nine starts out of ten are of iOS's widgets and of its lock screen's wallpapers. The simulator's push service also asks Apple again seven to ten times a second for as long as it runs. A trial of 26 December (run 51966993424) shows what they take: a third of what the Mac does until the first test, most of it as iOS starts.

[`quiet.py`](../../launcher/Harness/quiet.py) has the simulator start without them. `run.sh` tries it on one Mac, each time on a simulator as new, for the harness, then for the gallery's UI tests:

| Phase | How the simulator starts |
|---|---|
| `plain` | as it comes, as main has it |
| `quiet` | without the widgets, the lock screen's wallpapers and the push service (`quiet.py`) |
| `slim` | without some 150 services more that no test uses (`slim.py`), diagnosticd among them |

It keeps, for each, the time the simulator took to boot, the gallery's to settle, the tests' results and times, the longest each test held the main thread, how long the harness's first keyboard took, which services launchd left out, and the harness's simulator's whole log; `watch.py` keeps what each program took of the Mac's processors, and the memory left, every five seconds. Nothing here fails a job.
