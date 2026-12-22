# Research: the guide's pushes

Research only, never merged: removed before the branch's pull request.

Two of the guide's UI tests, and one of the own certificate's, find the
gallery's main thread held 3 to 200 s, at times, as the guide pushes the
setup, Cartouche Cloud or Import signing certificate in its sheet; never
Storage, the one of the four pages without `.navigationBarTitleDisplayMode(.inline)`.
`research.patch` makes that mode a switch (`launcher/Sources/ResearchSwitch.swift`)
and logs each body of the console, the guide and the four pages with
`View._printChanges()`; `GuidePushResearch.swift` pushes each page three
times a launch, two launches, as it is and with the other mode, the setup
and Cartouche Cloud also with the guide's sheet without its Done, then twice
more with UIKit's layout feedback loop debugging on; `summary.py` says what
the main thread's watch found during each push.
