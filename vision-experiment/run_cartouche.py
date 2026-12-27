#!/usr/bin/env python3
"""For the experiment only: the real Cartouche in an Apple Vision Pro
simulator, with a test game, in Cartouche's place, reopened by Cartouche and
by hand, and behind its console. Keeps the logs, screenshots and crashes.

usage: run_cartouche.py OUT CARTOUCHE.app GUEST.app BUNDLE WAYS TRIES [DEVICE]

WAYS, separated by commas: place (LiveContainer's own reopening), open3,
open4... (Cartouche opens itself that many times), late (the window fix once
visionOS has taken the window away), window (the whole window fix), both (four
opens and the window fix), byhand (Cartouche leaves, opened again from
outside), console (behind the console).
DEVICE: vision (default) or ipad.
"""
import json
import pathlib
import shutil
import subprocess
import sys
import time

OUT = pathlib.Path(sys.argv[1])
APP, GUEST, BUNDLE = sys.argv[2], pathlib.Path(sys.argv[3]), sys.argv[4]
WAYS = sys.argv[5].split(",")
TRIES = int(sys.argv[6])
DEVICE = sys.argv[7] if len(sys.argv) > 7 else "vision"
GAME = "org.nxnative.0000000000000001.app"
OUT.mkdir(parents=True, exist_ok=True)
START = time.time()


def say(text):
    print(f"[{time.time() - START:6.1f} s] {text}", flush=True)


def run(*args, timeout=120, check=False):
    try:
        done = subprocess.run(args, capture_output=True, text=True, timeout=timeout)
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


def lines(path=ESSAI):
    try:
        return path.read_text(errors="replace").splitlines()
    except OSError:
        return []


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
    simctl("io", UDID, "screenshot", str(OUT / f"{name}.png"), timeout=60)


def processes():
    listing = run("ps", "-axo", "pid=,etime=,command=")
    return [line.strip()[:160] for line in listing.splitlines()
            if "LiveContainer.app/" in line and "xcodebuild" not in line and "ps -axo" not in line]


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
print(run("otool", "-hv", str(target / "Guest")), flush=True)
run("codesign", "-s", "-", "--force", str(target / "Guest"))
simctl("terminate", UDID, BUNDLE)
time.sleep(2)


def orders(way):
    """How many times Cartouche opens itself, which part of the window fix
    runs in the game, and how the game starts."""
    opens = {"both": "4"}.get(way, way[4:] if way.startswith("open") else "2")
    window = {"late": "late", "window": "whole", "both": "whole"}.get(way, "none")
    return ["byhand" if way == "byhand" else "itself", "opens " + opens, "window " + window,
            "keep" if way == "console" else "leave", "play"]


number = 0
for turn in range(1, TRIES + 1):
    for way in WAYS:
        number += 1
        name = f"{number:02d}-{way}-{turn}"
        with ESSAI.open("a") as file:
            file.write(f"=== {name}\n")
        since, game_since = len(lines()), len(game_lines())
        simctl("launch", UDID, BUNDLE)
        wait_for([" active"], since, 40)
        time.sleep(4)
        order(*orders(way))
        wait_for(["order: play"], since, 15)
        if way == "byhand":
            end = time.time() + 25
            while time.time() < end and processes():
                time.sleep(0.5)
            time.sleep(3)
            shot(name + "-gone")
            simctl("launch", UDID, BUNDLE)
        started = wait_for([" game: starts"], game_since, 25, game_lines)
        time.sleep(8)
        shot(name + "-game")
        mine = game_lines()[game_since:]
        say(f"{name}: game {'started' if started else 'did not start'}; "
            + (([line for line in mine if "game: second" in line] or ["no second of the game"])[-1]))
        say("   cartouche: " + ((lines()[since:] or ["nothing"])[-1]))
        for line in processes():
            say("   " + line)
        if way == "console":
            order("console")
            time.sleep(4)
            shot(name + "-console")
            order("resume")
            time.sleep(4)
            shot(name + "-resumed")
            order("quit")
            time.sleep(5)
        simctl("terminate", UDID, BUNDLE, timeout=30)
        time.sleep(3)
        (DOCUMENTS / "go.txt").unlink(missing_ok=True)
        if not started and way != "console":
            # What this try left for the next start: the game, started now and
            # ended.
            game_since = len(game_lines())
            simctl("launch", UDID, BUNDLE)
            wait_for([" game: starts"], game_since, 20, game_lines)
            time.sleep(2)
            simctl("terminate", UDID, BUNDLE, timeout=30)
            time.sleep(3)

(OUT / "essai.txt").write_text("\n".join(lines()) + "\n")
(OUT / "game.txt").write_text("\n".join(game_lines()) + "\n")
say("crashes")
reports = pathlib.Path.home() / "Library" / "Logs" / "DiagnosticReports"
for path in sorted(reports.glob("*.ips")):
    if path.name.startswith(("Live", "Cartouche", "Guest")):
        say("   " + path.name)
        shutil.copy(path, OUT)
say("the system's log")
with (OUT / "system.txt").open("w") as file:
    subprocess.run(["xcrun", "simctl", "spawn", UDID, "log", "show", "--style", "compact", "--last",
                    f"{int((time.time() - START) / 60) + 1}m", "--predicate",
                    'process == "LiveContainer" OR process == "LiveProcess" OR eventMessage CONTAINS "' + BUNDLE + '"'],
                   stdout=file, stderr=subprocess.STDOUT, timeout=420, check=False)
size = (OUT / "system.txt").stat().st_size
say(f"system.txt {size / 1e6:.1f} MB")
run("gzip", "-f", str(OUT / "system.txt"))
simctl("shutdown", UDID, timeout=60)
say("done")
