"""The guide's three other ways of opening its pages, for the research:
copies of launcher/Sources/CartoucheGuideView.swift, each changed by exact
replacements, which stop when the guide no longer has what they replace."""
import sys

guide = open("launcher/Sources/CartoucheGuideView.swift").read()
out = sys.argv[1]

STATES = """    @State private var showingSetup = false
    @State private var showingSigning = false
    @State private var showingStorage = false
    @State private var showingCloud = false
"""
DESTINATIONS = """        .navigationDestination(isPresented: $showingSetup) {
            CartoucheSetupView()
        }
        .navigationDestination(isPresented: $showingStorage) {
            CartoucheStorageView()
        }
        .navigationDestination(isPresented: $showingSigning) {
            CartoucheSigningView()
        }
        .navigationDestination(isPresented: $showingCloud) {
            CartoucheCloudPage()
        }
"""
PAGES = {"showingSetup": ".setup", "showingStorage": ".storage", "showingSigning": ".signing", "showingCloud": ".cloud"}


def put(text, old, new, times=1):
    if text.count(old) != times:
        sys.exit(f"{text.count(old)} times in the guide, not {times}: {old[:80]!r}")
    return text.replace(old, new)


def body(text, name, log):
    """The struct renamed NAME, its file's head replaced, its body logged as LOG."""
    text = text[text.index("import SwiftUI"):]
    text = put(text, "struct CartoucheGuideView: View {", f"struct {name}: View {{")
    text = put(text, "    var body: some View {\n        let progress = guide.progress(entries)\n",
               f"    var body: some View {{\n        let _ = ResearchLog.body(\"{log}\")\n        let _ = Self._printChanges()\n"
               "        let progress = guide.progress(entries)\n")
    return "//  Research only, never merged (.github/guide-push-research).\n\n" + text


def actions(text, form):
    for state, page in PAGES.items():
        old = f"{state} = true"
        if old not in text:
            sys.exit(f"nothing sets {state}")
        text = text.replace(old, form.format(page))
    return text


# One destination for the four pages, by the page's value.
item = body(guide, "ResearchGuideItem", "Guide")
item = put(item, STATES, "    @State private var page: ResearchPage?\n")
item = put(item, DESTINATIONS, """        .navigationDestination(item: $page) { page in
            switch page {
            case .setup: CartoucheSetupView()
            case .storage: CartoucheStorageView()
            case .signing: CartoucheSigningView()
            case .cloud: CartoucheCloudPage()
            }
        }
""")
item = actions(item, "page = {}")
open(f"{out}/ResearchGuideItem.swift", "w").write(item)

# The pages as values of the stack's path.
path = body(guide, "ResearchGuidePath", "Guide")
path = put(path, STATES, "")
path = put(path, DESTINATIONS, "")
path = put(path, "    let onPlay: (LCAppModel) -> Void\n", "    let onPlay: (LCAppModel) -> Void\n    /// Opens a page over the guide.\n    let onOpen: (ResearchPage) -> Void\n")
path = put(path, "onPlay: @escaping (LCAppModel) -> Void) {", "onPlay: @escaping (LCAppModel) -> Void, onOpen: @escaping (ResearchPage) -> Void) {")
path = put(path, "        self.onPlay = onPlay\n", "        self.onPlay = onPlay\n        self.onOpen = onOpen\n")
path = actions(path, "onOpen({})")
open(f"{out}/ResearchGuidePath.swift", "w").write(path)

# As it is, without the environment's openURL, read in the guide.
bare = body(guide, "ResearchGuideBare", "Guide")
bare = put(bare, "    @Environment(\\.openURL) private var openURL\n", "")
if bare.count("openURL(") != 3:
    sys.exit(f"openURL( {bare.count('openURL(')} times")
bare = bare.replace("openURL(", "UIApplication.shared.open(")
open(f"{out}/ResearchGuideBare.swift", "w").write(bare)
for name in ("Item", "Path", "Bare"):
    text = open(f"{out}/ResearchGuide{name}.swift").read()
    print(name, len(text.splitlines()), "lines;", sum(text.count(state) for state in PAGES), "states left")
