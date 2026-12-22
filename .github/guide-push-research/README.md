# Research: the pages the guide opens

Research only, never merged: taken out before the branch's pull request.

Since 10 December, the gallery's main thread is held 3 s to 5 min, one time
in five, as the guide opens one of its four pages (Cartouche Cloud, the
setup, Storage, Import signing certificate), each by a
`navigationDestination(isPresented:)` of its own: 40 times in 202, against 3
in 1,046 for the same pages opened by a `NavigationLink` of the System page.
The looks at the main thread show the four destinations asked for again and
again, and the page opened put in the stack again each time.

`GuidePushResearch.swift` opens each page three times a launch, with four
ways for the guide to open them, chosen by a launch argument
(`Sources/ResearchSwitch.swift`):

| Way | How | Rounds of the four pages |
|---|---|---|
| `asis` | a `navigationDestination(isPresented:)` for each page, as now | 3 |
| `item` | one `navigationDestination(item:)` for the four | 5 |
| `path` | the pages as values of `NavigationStack(path:)` | 5 |
| `bare` | as now, in a guide that does not read the environment's `openURL` | 3 |

`Sources/ResearchGuide….swift` are the guide as it is but for that, made by
`make_variants.py` from `launcher/Sources/CartoucheGuideView.swift`.
`research.patch` puts them behind the home's sheet, logs each body of the
home, the guide and its pages with what changed (`View._printChanges()`) and
has the watch keep 120 looks of a hold rather than 8. `summary.py` says how
often each way was held, and in what.
