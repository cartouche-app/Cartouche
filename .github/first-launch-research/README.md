# Research: the gallery's first launch after a simulator starts

Research only, never merged: taken out before the branch's pull request.

One UI test job on an iPhone out of four lost minutes at its first tests: the
gallery's main thread cleared the app's icon badge, a call that waits behind
the one that takes the old warnings away, itself waiting for iOS's
notification service, which answers minutes after a simulator starts. The
branch clears the badge on another thread, and `uitests.sh` starts the tests
once that service answers.

`run.sh`, sourced by `launcher/Gallery/uitests.sh` in place of its tests, runs
on one Mac:

| Phase | What it does |
|---|---|
| `waited` | the simulator started, the gallery opened until the service answers, then two tests, as the branch has it |
| `early` | the same without that wait: the tests begin while iOS still starts |
| `quiet` | as `waited`, with the simulator's push service, `apsd`, stopped once it has booted (`quiet-after`) or as it boots (`quiet-during`): on the CI's Macs it asks Apple again and again, for a fifth of the processors with what it logs |
| `main` | the same with the badge cleared on the main thread, as main has it |
| `stopped` | `NotificationServiceUITests`, which stops the service, the badge cleared as the branch does; `stopped-main`, as main does, which it must see |

`watch.py` keeps what each process took of the Mac's processors every five
seconds, `stamp.py` the time of each line. `research.patch` adds the switch
between the two ways, `-ResearchBadgeOnMain 1`. Nothing here fails a job.
