#!/usr/bin/env python3
"""For the experiment only: the real Cartouche in an Apple Vision Pro
simulator, with a test game, in Cartouche's place and behind its console.
Prints what each start says, and keeps it with pictures and crashes.

usage: run_cartouche.py OUT CARTOUCHE.app GUEST.app BUNDLE WAYS TRIES MINUTES [DEVICE]

WAYS, separated by commas: place2, place4... (Cartouche opens itself that many
times, and no more), fix2, fix4... (and CartoucheVisionWindow.m runs in the
process that starts), back2... (as fix2, then the game goes back to Cartouche
by its Home button), lost2... (the same without the fix), uikit4, open4,
forced4 (four openings, and the game asks for its lost window that way first,
then the others), console (behind the console).
MINUTES: no start is begun later than that after this script began.
DEVICE: vision (default) or ipad.
"""
import json
import pathlib
import re
import shutil
import subprocess
import sys
import time

OUT = pathlib.Path(sys.argv[1])
APP, GUEST, BUNDLE = sys.argv[2], pathlib.Path(sys.argv[3]), sys.argv[4]
WAYS = sys.argv[5].split(",")
TRIES = int(sys.argv[6])
MINUTES = float(sys.argv[7])
DEVICE = sys.argv[8] if len(sys.argv) > 8 else "vision"
GAME = "org.nxnative.0000000000000001.app"
OUT.mkdir(parents=True, exist_ok=True)
START = time.time()
REPORTS = pathlib.Path.home() / "Library" / "Logs" / "DiagnosticReports"
SYSTEM = OUT / "system.txt"


def say(text):
    print(f"[{time.time() - START:6.1f} s] {text}", flush=True)


def run(*args, timeout=120, check=False):
    try:
        done = subprocess.run(args, capture_output=True, text=True, errors="replace", timeout=timeout)
    except subprocess.TimeoutExpired:
        say("too long: " + " ".join(args)[:200])
        return ""
    if done.returncode:
        say(f"{' '.join(args)[:200]}: {done.returncode} {done.stderr.strip()[:400]}")
        if check:
            sys.exit(1)
    return done.stdout.strip()


def simctl(*args, **more):
    return run("xcrun", "simctl", *args, **more)


def device():
    platform, wanted = {"vision": ("xrOS", "Apple Vision Pro"), "ipad": ("iOS", "iPad Pro 13-inch (M5)")}[DEVICE]
    runtimes = [r for r in json.loads(simctl("list", "-j", "runtimes", check=True))["runtimes"]
                if r.get("isAvailable") and f"SimRuntime.{platform}-" in r["identifier"]]
    runtime = max(runtimes, key=lambda r: tuple(int(n) for n in r["version"].split(".")))
    kinds = runtime.get("supportedDeviceTypes", [])
    kind = next((k for k in kinds if k["name"] == wanted), kinds[0])
    say(f"{kind['name']}, {runtime['identifier']} ({runtime['buildversion']})")
    return simctl("create", "Cartouche " + kind["name"], kind["identifier"], runtime["identifier"], check=True)


UDID = device()
simctl("boot", UDID, timeout=300)
subprocess.run(["open", "-a", "Simulator", "--args", "-CurrentDeviceUDID", UDID], check=False)
simctl("bootstatus", UDID, "-b", timeout=900)
say("booted")
time.sleep(20)
simctl("install", UDID, APP, timeout=300, check=True)
DATA = pathlib.Path(simctl("get_app_container", UDID, BUNDLE, "data", check=True))
DOCUMENTS = DATA / "Documents"
ESSAI = DOCUMENTS / "essai.txt"
say("installed")

# The system's log, as it comes: kept whole, printed start by start.
WATCHER = subprocess.Popen(
    ["xcrun", "simctl", "spawn", UDID, "log", "stream", "--style", "compact", "--level", "default", "--predicate",
     'process == "LiveContainer" OR process == "LiveProcess" OR eventMessage CONTAINS "LiveProcess" OR '
     '(eventMessage CONTAINS "' + BUNDLE + '" AND (process == "SurfBoard" OR process == "SpringBoard" OR '
     'process == "runningboardd" OR process == "lsd" OR process == "pkd"))'],
    stdout=SYSTEM.open("w"), stderr=subprocess.STDOUT)


def lines(path=ESSAI):
    try:
        return path.read_text(errors="replace").splitlines()
    except OSError:
        return []


def game_documents():
    return sorted((DOCUMENTS / "Data" / "Application").glob("*/Documents"))


def game_lines():
    found = []
    for path in (DOCUMENTS / "Data" / "Application").glob("*/Documents/log.txt"):
        found += lines(path)
    return found


def wait_for(words, since, limit, read=lines):
    end = time.time() + limit
    while time.time() < end:
        for line in read()[since:]:
            if any(word in line for word in words):
                return line
        time.sleep(0.4)
    return None


def order(*orders):
    part = DOCUMENTS / "go.part"
    part.write_text("\n".join(orders))
    part.rename(DOCUMENTS / "go.txt")


def shot(name):
    simctl("io", UDID, "screenshot", "--type=jpeg", str(OUT / f"{name}.jpg"), timeout=60)


def processes():
    listing = run("ps", "-axo", "pid=,etime=,command=")
    return [line.strip()[:200] for line in listing.splitlines()
            if "LiveContainer.app/" in line and "xcodebuild" not in line and "ps -axo" not in line]


def show(title, found, most=80):
    """Prints FOUND, the middle left out past MOST lines."""
    print(f"  --- {title} ({len(found)})")
    if len(found) > most:
        found = found[:most * 2 // 3] + ["  ..."] + found[-(most // 3):]
    for line in found:
        print("  " + line[:420])
    sys.stdout.flush()


def told(found):
    """The game's lines, of its seconds those alone where something moved."""
    kept, last = [], None
    for line in found:
        if "game: second" in line:
            state = line.split("scenes", 1)[-1] + str("frames 0" in line)
            if state == last:
                continue
            last = state
        kept.append(line)
    return kept


KEY = re.compile(r"Handling open application|Preparing to launch process|exited for reason|Setting foreground state"
                 r"|got new scene request|unspecified launch intent|did enter background|transition from|denied|refus"
                 r"|not allowed to|Security|terminat|[Cc]rash|Error creating|resuming|did begin launching")


def told_by_system(since):
    """What the system's log says since SINCE: our own lines, then those that
    say what became of the app and of LiveProcess."""
    ours, others = [], []
    with SYSTEM.open(errors="replace") as file:
        file.seek(since)
        for line in file:
            line = line.rstrip()
            if not re.match(r"\d{4}-\d\d-\d\d ", line):
                continue
            text = re.sub(r"SFBSystemService-[0-9A-F-]{36}", "SCENE", line[11:])
            text = re.sub(r"<SFBSceneSession(?:Modifier)?:? ?0x[^>]*>", "<session>", text)
            text = re.sub(r"0x[0-9a-f]+", "", text)
            if "[essai]" in line or "[Cartouche]" in line:
                ours.append(text)
            elif re.search(r" LiveContainer\[", line):
                if re.search(r" [EF]  ?LiveContainer\[.*([Ss]cene|[Ee]xtension|LiveProcess)", line):
                    others.append(text)
            elif "LiveProcess" in line or KEY.search(line):
                others.append(text)
    return ours, others


seen_reports = set(REPORTS.glob("*.ips"))


def crashes():
    for path in sorted(set(REPORTS.glob("*.ips")) - seen_reports):
        seen_reports.add(path)
        if not path.name.startswith(("Live", "Cartouche", "Guest", "SurfBoard")):
            continue
        shutil.copy(path, OUT)
        print("  --- crash " + path.name)
        try:
            body = json.loads(path.read_text(errors="replace").split("\n", 1)[1])
            print("  " + json.dumps(body.get("exception")) + " " + json.dumps(body.get("termination"))[:600])
            print("  " + json.dumps(body.get("asi"))[:900])
            thread = body["threads"][body.get("faultingThread", 0)]
            images = body["usedImages"]
            for frame in thread["frames"][:24]:
                image = images[frame["imageIndex"]].get("name", "?")
                print(f"    {image} {frame.get('symbol', '')} +{frame.get('symbolLocation', frame['imageOffset'])}")
        except (KeyError, ValueError, IndexError) as problem:
            print(f"  not read: {problem!r}")
        sys.stdout.flush()


def sample(pid, name):
    """Where a process that waits is, thread by thread."""
    path = OUT / f"{name}.sample.txt"
    run("sudo", "-n", "sample", str(pid), "1", "-mayDie", "-file", str(path), timeout=90)
    run("sudo", "-n", "chmod", "a+r", str(path))
    found = lines(path)
    start = next((n for n, line in enumerate(found) if line.startswith("Call graph")), 0)
    show(f"sample of {name}", found[start:start + 90], 90)


simctl("launch", UDID, BUNDLE)
say("first launch: " + str(wait_for(["starts"], 0, 60)))
time.sleep(8)
shot("00-first")
simctl("terminate", UDID, BUNDLE)
target = DOCUMENTS / "Applications" / GAME
target.parent.mkdir(parents=True, exist_ok=True)
shutil.copytree(GUEST, target)
since = len(lines())
simctl("launch", UDID, BUNDLE)
wait_for(["starts"], since, 60)
time.sleep(4)
order("sign")
say("the game: " + str(wait_for(["signed", "no game"], since, 60)))
run("codesign", "-s", "-", "--force", str(target / "Guest"))
simctl("terminate", UDID, BUNDLE)
time.sleep(2)

MECHANISMS = ["uikit", "open", "forced"]


def orders(way):
    """How many times Cartouche opens itself, whether the window fix runs in
    the game, how the game asks for its window without it, and where the game
    starts."""
    if way == "console":
        return ["itself", "opens 2", "window none", "bench none", "keep", "play"]
    kind, opens = re.match(r"([a-z]+)(\d+)$", way).groups()
    bench = "none"
    if kind in MECHANISMS:
        first = MECHANISMS.index(kind)
        bench = ",".join(MECHANISMS[first:] + MECHANISMS[:first])
    return ["itself", "opens " + opens, "window " + ("fix" if kind in ("fix", "back") else "none"), "bench " + bench,
            "leave", "play"]


def window_of(found):
    """The state of the last window FOUND's lines tell of."""
    for line in reversed(found):
        states = re.findall(r"\S+ (active|inactive|background|unattached)\b", line.split("scenes [", 1)[-1]) \
            if "scenes [" in line else []
        if states:
            return "active" if "active" in states else states[0]
    return "not seen"


def go_back(name):
    """The game's Home button, then Back to Cartouche: what the player sees
    of Cartouche."""
    since = len(lines())
    folders = game_documents()
    if not folders:
        say(f"{name}: no folder of the game's")
        return
    (folders[-1] / "back.txt").write_text("back\n")
    time.sleep(3)
    shot(name + "-home")
    again = wait_for([" cartouche: starts"], since, 20)
    time.sleep(8)
    shot(name + "-cartouche")
    state = window_of(lines()[since:])
    say(f"{name}: back, Cartouche {'started' if again else 'did not start'}, its window {state if again else 'none'}")
    if not again or state != "active":
        print("  tap on the icon: " + simctl("launch", UDID, BUNDLE))
        time.sleep(4)
        shot(name + "-cartouche-tapped")
        say(f"{name}: once the icon is tapped, its window is {window_of(lines()[since:])}")


def attempt(name, way):
    with ESSAI.open("a") as file:
        file.write(f"=== {name}\n")
    since, game_since = len(lines()), len(game_lines())
    simctl("launch", UDID, BUNDLE)
    wait_for([" active"], since, 40)
    time.sleep(3)
    system_since = SYSTEM.stat().st_size
    order(*orders(way))
    wait_for(["order: play"], since, 15)
    started = wait_for([" game: starts"], game_since, 25, game_lines)
    if way == "console":
        time.sleep(4)
    elif re.match("uikit|open|forced", way):
        wait_for(["bench ends"], game_since, 25, game_lines)
    else:
        time.sleep(8)
    shot(name + "-game")
    state = window_of([line for line in game_lines()[game_since:] if "game: second" in line])
    say(f"{name}: game {'started' if started else 'did not start'}, its window {state}")
    there = processes()
    if way == "console":
        for line in there:
            sample(line.split()[0], name + ("-LiveProcess" if "/LiveProcess" in line else "-LiveContainer"))
        order("console")
        time.sleep(3)
        shot(name + "-console")
        order("quit")
        time.sleep(4)
    elif started:
        if state == "background":
            # A tap on Cartouche's icon, while the game has no window.
            print("  tap on the icon: " + simctl("launch", UDID, BUNDLE))
            time.sleep(4)
            shot(name + "-tapped")
            state = window_of([line for line in game_lines()[game_since:] if "game: second" in line])
            say(f"{name}: once the icon is tapped, its window is {state}")
        if re.match("back|lost", way):
            go_back(name)
    show("processes", there)
    show("Cartouche", lines()[since:], 30)
    show("the game", told(game_lines()[game_since:]), 60)
    ours, others = told_by_system(system_since)
    show("our lines in the system's log", ours, 60)
    show("the system", others, 150 if way == "console" else 70)
    crashes()
    (OUT / "essai.txt").write_text("\n".join(lines()) + "\n")
    (OUT / "game.txt").write_text("\n".join(game_lines()) + "\n")
    simctl("terminate", UDID, BUNDLE, timeout=30)
    time.sleep(2)
    (DOCUMENTS / "go.txt").unlink(missing_ok=True)
    if not started and way != "console":
        # What this try left for the next start: the game, started now and
        # ended.
        game_since = len(game_lines())
        simctl("launch", UDID, BUNDLE)
        wait_for([" game: starts"], game_since, 20, game_lines)
        time.sleep(2)
        simctl("terminate", UDID, BUNDLE, timeout=30)
        time.sleep(2)


number = 0
for turn in range(1, TRIES + 1):
    for way in WAYS:
        if time.time() - START > MINUTES * 60 or (way == "console" and turn > 1):
            continue
        number += 1
        attempt(f"{DEVICE}-{number:02d}-{way}-{turn}", way)

WATCHER.terminate()
time.sleep(1)
crashes()
say(f"system.txt {SYSTEM.stat().st_size / 1e6:.1f} MB")
run("gzip", "-f", str(SYSTEM))
simctl("shutdown", UDID, timeout=60)
say("done")
