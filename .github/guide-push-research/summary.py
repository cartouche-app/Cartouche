#!/usr/bin/env python3
"""What the research's UI tests found (GuidePushResearch.swift), from what
uitests.sh kept in OUT: each push of a page from the guide, the main
thread's waits during it (gallery-main-thread.txt), the bodies SwiftUI
evaluated meanwhile and why (ResearchLog and View._printChanges, in
gallery-console.txt), and what UIKit's layout feedback loop debugging said.

    python3 summary.py OUT
"""
import collections
import datetime
import os
import re
import sys

STAMP = r"(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d{3})Z"


def when(text):
    return datetime.datetime.strptime(text, "%Y-%m-%d %H:%M:%S.%f").replace(tzinfo=datetime.timezone.utc).timestamp()


def read(path):
    try:
        with open(path, errors="replace") as file:
            return file.read()
    except OSError:
        return ""


def main(out):
    # The test's own steps, from xcodebuild's log.
    steps = []
    for line in read(os.path.join(out, "xcodebuild.log")).splitlines():
        found = re.search(r"RESEARCH-TEST " + STAMP + r" (.*)$", line)
        if found:
            steps.append((when(found.group(1)), found.group(2)))
    # The pushes: name, page, mode, pushed, shown after, back.
    pushes = []
    for at, text in steps:
        found = re.match(r"pushed (GuidePushResearch\.(\w+)\.(\w+)\.(\d+)\.(\d+))$", text)
        if found:
            pushes.append({"name": found.group(1), "page": found.group(2), "mode": found.group(3),
                           "pushed": at, "end": None, "shown": None, "waits": [], "bodies": collections.Counter(),
                           "held": collections.Counter(), "changes": collections.Counter()})
            continue
        found = re.match(r"(shown|never shown) (\S+) after ([\d.]+) s$", text)
        if found and pushes and pushes[-1]["name"] == found.group(2):
            pushes[-1]["shown"] = float(found.group(3)) if found.group(1) == "shown" else None
            continue
        found = re.match(r"(back|never back) (\S+)$", text)
        if found and pushes and pushes[-1]["name"] == found.group(2):
            pushes[-1]["end"] = at
    for push in pushes:
        if push["end"] is None:
            push["end"] = push["pushed"] + 300

    # The main thread's waits, as the watch wrote them down: each ends as
    # it is written.
    waits = []
    for paragraph in read(os.path.join(out, "gallery-main-thread.txt")).split("\n\n"):
        first = paragraph.strip().split("\n", 1)[0]
        found = re.match(STAMP + r" the main thread took (\d+) ms to answer, from ([\d.]+) s: (\d+) ms counted"
                         r"(?:, (\d+) ms not counted on a Mac short of memory)?", first)
        if not found:
            continue
        end = when(found.group(1))
        took = int(found.group(2))
        counted = int(found.group(4)) or int(found.group(5) or 0)
        marks = [mark for mark in ("UINavigationController", "UINavigationBar", "BarAppearanceBridge", "ToolbarBridge",
                                   "updateEdgeEffect", "_hiddenPocketEdges", "UICollectionView", "setRootView",
                                   "ObservationGraphMutation", "_updateContentOverlayInsets", "safeAreaInsets",
                                   "CartoucheGuideView", "CartoucheGamesView", "CartoucheSetupView",
                                   "CartoucheCloudPage", "CartoucheSigningView", "CartoucheStorageView")
                 if mark in paragraph]
        waits.append({"start": end - took / 1000, "end": end, "took": took, "counted": counted, "marks": marks})

    # The bodies, each with what _printChanges said after it.
    bodies = []
    last = None
    for line in read(os.path.join(out, "gallery-console.txt")).splitlines():
        found = re.search(r"RESEARCH " + STAMP + r" body (\w+)", line)
        if found:
            last = [when(found.group(1)), found.group(2), ""]
            bodies.append(last)
            continue
        found = re.match(r"\s*(Cartouche\w+): (.*)$", line)
        if found and last is not None and not last[2]:
            last[2] = found.group(2)[:120]

    for push in pushes:
        for wait in waits:
            if wait["end"] > push["pushed"] - 0.5 and wait["start"] < push["end"]:
                push["waits"].append(wait)
        for at, view, changed in bodies:
            if push["pushed"] <= at <= push["end"]:
                push["bodies"][view] += 1
                if any(wait["start"] <= at <= wait["end"] and wait["took"] >= 1000 for wait in push["waits"]):
                    push["held"][view] += 1
                    push["changes"][f"{view}: {changed}"] += 1

    lines = ["## Pushes from the guide", "",
             "| Page | Title mode | Pushes | Held 2 s or more | Held 1 s or more | Longest (ms) | Shown after (s) |",
             "|---|---|---|---|---|---|---|"]
    cells = collections.OrderedDict()
    for push in pushes:
        cells.setdefault((push["page"], push["mode"]), []).append(push)
    for (page, mode), group in cells.items():
        longest = [max([wait["took"] for wait in push["waits"]] or [0]) for push in group]
        shown = [push["shown"] for push in group]
        lines.append(f"| {page} | {mode} | {len(group)} | {sum(1 for ms in longest if ms >= 2000)} "
                     f"| {sum(1 for ms in longest if ms >= 1000)} | {max(longest or [0])} "
                     f"| {', '.join('never' if s is None else f'{s:.1f}' for s in shown)} |")
    lines += ["", "## Each push", ""]
    for push in pushes:
        held = ", ".join(f"{wait['took']} ms ({wait['counted']} counted; {' '.join(wait['marks'][:8])})"
                         for wait in push["waits"]) or "none"
        bodies_text = ", ".join(f"{view} {count}" for view, count in push["bodies"].most_common()) or "none"
        lines.append(f"- {push['name']}: shown after {push['shown']} s; waits: {held}; bodies: {bodies_text}")
        if push["held"]:
            lines.append("  - bodies while held: " + ", ".join(f"{view} {count}" for view, count in push["held"].most_common()))
            for change, count in push["changes"].most_common(6):
                lines.append(f"  - {count} × {change}")
    console = read(os.path.join(out, "gallery-console.txt"))
    loops = [match.start() for match in re.finditer(r"(?i)feedback loop", console)]
    lines += ["", "## UIKit's layout feedback loop debugging", ""]
    if loops:
        start = console.rfind("\n", 0, loops[0]) + 1
        lines += ["```"] + console[start:].splitlines()[:250] + ["```"]
    else:
        lines.append("Nothing said of a feedback loop.")
    text = "\n".join(lines) + "\n"
    print(text)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a") as file:
            file.write(text[:60000])


if __name__ == "__main__":
    main(sys.argv[1])
