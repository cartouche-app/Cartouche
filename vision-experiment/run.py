#!/usr/bin/env python3
"""Runs the test app in an Apple Vision Pro simulator, several ways of
reopening it, and keeps its log, screenshots and the system's log.

usage: run.py OUT APP VARIANTS TRIES
"""
import json
import pathlib
import subprocess
import sys
import time

OUT = pathlib.Path(sys.argv[1])
APP = sys.argv[2]
VARIANTS = sys.argv[3].split(",")
TRIES = int(sys.argv[4])
BUNDLE = "test.reopen"
OUT.mkdir(parents=True, exist_ok=True)
START = time.time()


def say(text):
    print(f"[{time.time() - START:6.1f} s] {text}", flush=True)


def simctl(*args, timeout=120, check=False):
    try:
        done = subprocess.run(["xcrun", "simctl", *args], capture_output=True, text=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        say("too long: simctl " + " ".join(args))
        return ""
    if done.returncode:
        say(f"simctl {' '.join(args)}: {done.returncode} {done.stderr.strip()[:400]}")
        if check:
            sys.exit(1)
    return done.stdout.strip()


def device():
    runtimes = [r for r in json.loads(simctl("list", "-j", "runtimes", check=True))["runtimes"]
                if r.get("isAvailable") and "xrOS" in r["identifier"]]
    if not runtimes:
        sys.exit("no visionOS runtime")
    runtime = max(runtimes, key=lambda r: tuple(int(n) for n in r["version"].split(".")))
    say(f"runtime {runtime['identifier']} {runtime['version']} ({runtime['buildversion']})")
    kinds = runtime.get("supportedDeviceTypes", [])
    say("device types: " + ", ".join(k["name"] for k in kinds))
    kind = next((k for k in kinds if k["name"] == "Apple Vision Pro"), kinds[0])
    return simctl("create", "Reopen " + kind["name"], kind["identifier"], runtime["identifier"], check=True)


UDID = device()
say("boots " + UDID)
simctl("boot", UDID, timeout=300)
subprocess.run(["open", "-a", "Simulator", "--args", "-CurrentDeviceUDID", UDID], check=False)
simctl("bootstatus", UDID, "-b", timeout=900)
say("booted")
time.sleep(20)
simctl("io", UDID, "screenshot", str(OUT / "00-home.png"))
simctl("install", UDID, APP, timeout=300, check=True)
DATA = pathlib.Path(simctl("get_app_container", UDID, BUNDLE, "data", check=True))
LOG = DATA / "Documents" / "log.txt"
say("installed, data in " + str(DATA))


def lines():
    try:
        return LOG.read_text(errors="replace").splitlines()
    except OSError:
        return []


def wait_for(words, since, limit):
    """Waits until a line after SINCE holds one of WORDS; that line or None."""
    end = time.time() + limit
    while time.time() < end:
        for line in lines()[since:]:
            if any(word in line for word in words):
                return line
        time.sleep(0.3)
    return None


def mark(text):
    LOG.parent.mkdir(parents=True, exist_ok=True)
    with LOG.open("a") as file:
        file.write("=== " + text + "\n")


def shot(name):
    simctl("io", UDID, "screenshot", str(OUT / f"{name}.png"), timeout=60)


number = 0
for turn in range(1, TRIES + 1):
    for variant in VARIANTS:
        number += 1
        name = f"{number:02d}-{variant}-{turn}"
        mark(name)
        since = len(lines())
        simctl("launch", UDID, BUNDLE)
        seen = wait_for(["launcher: scene"], since, 20)
        active = wait_for(["active"], since, 15)
        time.sleep(2.5)
        shot(name + "-a")
        go = DATA / "Documents" / "go.txt"
        go.write_text(variant)
        gone = wait_for(["goes:"], since, 10)
        if variant.endswith("outside"):
            time.sleep(5)
            shot(name + "-b-gone")
            simctl("launch", UDID, BUNDLE)
        started = wait_for(["game: starts"], since, 12)
        time.sleep(6)
        shot(name + "-c")
        last = [line for line in lines()[since:] if " game: second" in line][-1:]
        say(f"{name}: launcher {'seen' if seen else 'not seen'}, {'went' if gone else 'did not go'}, "
            f"game {'started' if started else 'did not start'}; {last[0] if last else 'no line of the game'}")
        simctl("terminate", UDID, BUNDLE, timeout=30)
        time.sleep(1.5)
        go.unlink(missing_ok=True)
        if not started:
            # What this try left for the next start: the game, started now and
            # ended.
            mark(name + " did not come back: its game started from outside, and ended")
            since = len(lines())
            simctl("launch", UDID, BUNDLE)
            wait_for(["game: starts", "launcher: starts"], since, 20)
            time.sleep(1.5)
            simctl("terminate", UDID, BUNDLE, timeout=30)
            time.sleep(1.5)
        if variant == VARIANTS[-1]:
            shot(name + "-d-ended")

(OUT / "log.txt").write_text("\n".join(lines()) + "\n")
say("the system's log")
with (OUT / "system.txt").open("w") as file:
    subprocess.run(["xcrun", "simctl", "spawn", UDID, "log", "show", "--style", "compact", "--last",
                    f"{int((time.time() - START) / 60) + 1}m", "--predicate",
                    f'eventMessage CONTAINS "{BUNDLE}"'], stdout=file, stderr=subprocess.STDOUT, timeout=420, check=False)
simctl("shutdown", UDID, timeout=60)
say("done")
