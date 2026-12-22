#!/usr/bin/env python3
"""What the research's UI tests found (GuidePushResearch.swift), from what
uitests.sh kept in OUT: how often, and how long, the main thread was held as
the guide opened a page, for each way of opening it (gallery-main-thread.txt);
then, for each hold, the bodies SwiftUI evaluated meanwhile and why
(ResearchLog and View._printChanges, in gallery-console.txt), and what the
main thread was in, look by look.

    python3 -I summary.py OUT [SWIFT-DEMANGLE …]
"""
import collections
import datetime
import os
import re
import subprocess
import sys

STAMP = r"(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d{3})Z"
WAYS = ("asis", "item", "path", "bare")
PAGES = ("cloud", "setup", "storage", "signing")
# Held: what a player calls frozen, and what the measures of the runs since
# 10 December counted.
HELD = 4000


def when(text):
    return datetime.datetime.strptime(text, "%Y-%m-%d %H:%M:%S.%f").replace(tzinfo=datetime.timezone.utc).timestamp()


def read(path):
    try:
        with open(path, errors="replace") as file:
            return file.read()
    except OSError:
        return ""


def pushes_of(log):
    """The pages opened, from the test's own lines."""
    pushes = []
    for line in log.splitlines():
        found = re.search(r"RESEARCH-TEST " + STAMP + r" (.*)$", line)
        if not found:
            continue
        at, text = when(found.group(1)), found.group(2)
        found = re.match(r"pushed (GuidePushResearch\.(\w+)\.(\w+)\.(\d+)\.(\d+))$", text)
        if found:
            pushes.append({"name": found.group(1), "page": found.group(2), "way": found.group(3),
                           "nth": int(found.group(5)), "pushed": at, "end": None, "shown": None, "waits": []})
        found = re.match(r"(shown|never shown) (\S+) after ([\d.]+) s$", text)
        if found and pushes and pushes[-1]["name"] == found.group(2) and found.group(1) == "shown":
            pushes[-1]["shown"] = float(found.group(3))
        # The wait is the push's until its page is left.
        found = re.match(r"(back|never back) (\S+)$", text)
        if found and pushes and pushes[-1]["name"] == found.group(2):
            pushes[-1]["end"] = at
        if text.startswith("end ") and pushes and pushes[-1]["end"] is None:
            pushes[-1]["end"] = at
    return pushes


def waits_of(text):
    """The main thread's waits, each written as it ended, with its looks."""
    for paragraph in text.split("\n\n"):
        lines = paragraph.strip().split("\n")
        found = re.match(STAMP + r" the main thread took (\d+) ms to answer, from ([\d.]+) s: (\d+) ms counted"
                         r"(?:, (\d+) ms not counted on a Mac short of memory)?", lines[0])
        if not found:
            continue
        end, took = when(found.group(1)), int(found.group(2))
        looks = []
        for line in lines[1:]:
            if re.match(r"  \S.*, from [\d.]+ s, \d+ ms, \d+ looks?:$", line):
                looks.append([])
            elif line.startswith("    ") and looks:
                looks[-1].append(re.sub(r" \+ \d+$", "", line.strip()))
            elif line.startswith("  "):
                # What the tests' accessibility held, or Metal: apart.
                looks.append([])
        yield {"start": end - took / 1000, "end": end, "took": took,
               "counted": int(found.group(4)) or int(found.group(5) or 0), "looks": [look for look in looks if look]}


def bodies_of(text):
    """The bodies evaluated, each with what changed, from the gallery's log."""
    bodies = []
    for line in text.splitlines():
        found = re.search(r"RESEARCH " + STAMP + r" body (\w+)", line)
        if found:
            bodies.append([when(found.group(1)), found.group(2), ""])
            continue
        found = re.match(r"\s*((?:Cartouche|Research)\w+): (.*?)\.?$", line)
        if found and bodies and not bodies[-1][2]:
            bodies[-1][2] = found.group(2)[:140]
    return bodies


def plain(names, demangle):
    """The functions' names, demangled where a demangler is given."""
    names = sorted(names)
    if not demangle:
        return dict(zip(names, names))
    done = subprocess.run(demangle + ["--simplified"], input="\n".join(name.split(" ", 1)[-1] for name in names),
                          capture_output=True, text=True, check=False).stdout.split("\n")
    return {name: f"{name.split(' ', 1)[0]} {new}" for name, new in zip(names, done)} if len(done) >= len(names) else dict(zip(names, names))


def main(out, demangle):
    pushes = pushes_of(read(os.path.join(out, "xcodebuild.log")))
    waits = list(waits_of(read(os.path.join(out, "gallery-main-thread.txt"))))
    bodies = bodies_of(read(os.path.join(out, "gallery-console.txt")))
    for push in pushes:
        end = push["end"] or push["pushed"] + 400
        push["waits"] = [wait for wait in waits if wait["end"] > push["pushed"] - 0.5 and wait["start"] < end]
        push["longest"] = max((wait["took"] for wait in push["waits"]), default=0)

    lines = ["## The guide's pages, by the way it opens them", "",
             "| Way | Opened | Held 4 s or more | First of a launch | Next ones | 2 s or more | Longest |", "|---|---|---|---|---|---|---|"]
    for way in WAYS:
        group = [push for push in pushes if push["way"] == way]
        if not group:
            continue
        first, later = [push for push in group if push["nth"] == 1], [push for push in group if push["nth"] > 1]
        held = lambda some: f"{sum(push['longest'] >= HELD for push in some)} of {len(some)}"
        lines.append(f"| {way} | {len(group)} | {sum(push['longest'] >= HELD for push in group)} | {held(first)} | {held(later)} "
                     f"| {sum(push['longest'] >= 2000 for push in group)} | {max(push['longest'] for push in group) / 1000:.1f} s |")
    lines += ["", "| Page | " + " | ".join(WAYS) + " |", "|---|" + "---|" * len(WAYS)]
    for page in PAGES:
        cells = []
        for way in WAYS:
            group = [push for push in pushes if push["way"] == way and push["page"] == page]
            cells.append(f"{sum(push['longest'] >= HELD for push in group)} of {len(group)}" if group else "-")
        lines.append(f"| {page} | " + " | ".join(cells) + " |")

    lines += ["", "## Each hold of 2 s or more", ""]
    for push in pushes:
        for wait in push["waits"]:
            if wait["took"] < 2000:
                continue
            during = [body for body in bodies if wait["start"] <= body[0] <= wait["end"]]
            count = collections.Counter(view for _, view, _ in during)
            why = collections.Counter(f"{view}: {changed}" for _, view, changed in during)
            lines.append(f"- {push['name']}: {wait['took']} ms, {wait['counted']} counted, {len(wait['looks'])} looks; "
                         f"shown after {push['shown']} s; bodies: "
                         + (", ".join(f"{view} {n}" for view, n in count.most_common()) or "none"))
            lines += [f"  - {n} × {change}" for change, n in why.most_common(8)]

    # What the holds of each way were in: the functions of the most looks,
    # each counted once a look, but those every wait shares.
    names = {frame for push in pushes for wait in push["waits"] if wait["took"] >= 2000 for look in wait["looks"] for frame in look}
    known = plain(names, demangle)
    for way in WAYS:
        looks = [look for push in pushes if push["way"] == way for wait in push["waits"] if wait["took"] >= 2000 for look in wait["looks"]]
        if not looks:
            continue
        count = collections.Counter(known[frame] for look in looks for frame in set(look))
        lines += ["", f"## Where {way} was held: {len(looks)} looks", ""]
        lines += [f"- {n} {name[:200]}" for name, n in count.most_common(400)
                  if n < len(looks) * 0.8 and re.search(r"Cartouche|Research|Navigation|BaseModifier|Destination|BarAppearance|setRootView|Toolbar|"
                                                         r"Environment|Preference|Observation|Sheet|EdgeEffect|SafeArea|safeArea|Accessib|Animat", name)][:60]
    text = "\n".join(lines) + "\n"
    print(text)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a") as file:
            file.write(text[:200000])


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2:])
