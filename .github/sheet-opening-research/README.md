# Research: the first opening of a game's sheet

Research only, never merged: taken out before the branch's pull request.

The first opening of a game's sheet in a launch holds the gallery's main
thread 1.1 to 1.5 s in the UI tests, of the 2 s they allow. A first run
(51944226732) timed three ways, six openings each: the sheet as main has it
(1,286 ms), each of its parts a view of its own (1,365 ms), what SwiftUI asks
of its types asked before (1,342 ms). Neither helps. Looked at every 4 ms, an
opening spends some 160 ms on the sections under the first screen, saves to
technical details, which nobody sees yet.

This run tries the sheet that builds those once it shows
(`Sources/ResearchLaterSheet.swift`, made from it by `make-later.py`).
`SheetOpeningResearch.swift` opens the sheet of the first game again and
again, once a launch, on one simulator; `run.sh`, sourced by
`launcher/Gallery/uitests.sh` in place of its tests, runs:

| Phase | What it does | What it keeps |
|---|---|---|
| openings | ten rounds of `asis`, the sheet as main has it, and `later` | `openings/` |
| looks | an opening each way, and `quiet`, `later` with fewer publications, the main thread looked at every 4 ms | `looks/` |
| films | an opening each way, the screen filmed | `films/openings.mp4` |
| screens | 51 screens of the sheet, `asis` and `later`, to compare pixel by pixel (`scenarios.py`) | `screens/` |
| keyboard | the console's keyboard taken, kept 0, 50 or 400 ms, then let go, on the iPhone and the iPad | `keyboard/` |

`Sources/ResearchSwitch.swift` reads the launch arguments and writes what the
research logs, in `gallery-console.txt`, the lines beginning `RESEARCH`.
`research.patch` lets the watch look that often, says what a wait took of the
processor and has the console open the sheet the launch arguments ask for
(`Sources/ResearchSheets.swift`). Nothing here fails a test.
