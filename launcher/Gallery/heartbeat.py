"""Says every minute that a build which prints nothing goes on, and what the
Mac has left of its memory and disk.

xcodebuild says nothing as it builds with -quiet, for minutes on GitHub's
Macs: the gallery and its UI tests (build.sh, for uitests.sh and capture.sh).
Such a silence was taken for a stuck run, and the run cancelled by hand: on
13 November the Full test pass of 0.12.1, 9 minutes into its screenshots
(run 43468883424), on 14 November #175's UI tests, 9 minutes into the
iPad's (run 43574954177), and its harness (harness.sh). A step that says
nothing for ten minutes is not stuck: with a line a minute, its log shows
it.

Five runs were cancelled again that morning in their iPad step, on GitHub's
Macs, lines or not and by no one known: the line says what the Mac has left
too, as a Mac short of memory or disk would show it there first.

build.sh runs its build through this file, which runs COMMAND as it is,
prints "   still WHAT: N s (memory free P%, disk free G GB)" every minute
until it ends, then exits as COMMAND did:

    python3 launcher/Gallery/heartbeat.py WHAT COMMAND [ARGUMENT...]

Under 30 % of the memory free, the line names the three processes that
hold the most of it, as top says them: "(memory free 9%, disk free 44.6 GB,
the most held by launchd_sim 2155M, Simulator 912M, xcodebuild 640M)". The
iPad's step of the harness and the screenshots' were cancelled on GitHub's
Macs once the memory free fell from about 55 % to 9 to 13 % within a few
minutes, and a line came 180 to 290 s late (runs 46565777833, 46565852853
and 46603328306, 1 December); the harness's main thread was held up 1.5 s
in madvise as it fell to 20 % (run 46610541336): the line says what took
it.

Python says the same of a block within beating(). The memory is macOS's
memory_pressure's, left out where it says nothing. HEARTBEAT_SECONDS sets
another time than a minute, for the tests (test_heartbeat.py). The harness,
whose xcodebuild goes through a filter, says the same from
launcher/Harness/harness.sh.

    python3 launcher/Gallery/heartbeat.py --mac

says which Mac this is and what it has left of its memory, as a line:
"macOS 27.2.1 (26B131), image 20261207.0423.1, 7168 MB, 3 processors,
memory free 30%", of what it can tell (mac()). GitHub's Macs of xcode-27
have 7 GB and 3 processors, of macOS 27.0.1 (image 20261123.0387) or, from
10 December, of macOS 27.2.1 (image 20261207.0423): there an iPhone
simulator just booted, which takes 200 to 325 s rather than 160, leaves 30 %
of the memory free rather than 63 %, the rest compressed and swapped out,
and the UI tests on an iPhone took half as long again, the gallery's main
thread held past the 2 s its watch allows in a test's run out of six rather
than one out of twenty-four (a probe of both images, run 48553560562, and
runs 48499594632 and 48532969307). uitests.sh says it as it starts and
before its tests, and where they fail.
"""

import contextlib
import os
import re
import shutil
import subprocess
import sys
import threading
import time


def every():
    """The seconds between two lines: a minute, or HEARTBEAT_SECONDS."""
    return float(os.environ.get("HEARTBEAT_SECONDS", "60"))


# The share of the memory free under which the line names what holds it.
LOW = 30


def most():
    """The three processes that hold the most memory, as top says them,
    "launchd_sim 2155M, Simulator 912M, xcodebuild 640M"; "" when top says
    nothing."""
    try:
        printed = subprocess.run(["top", "-l", "1", "-o", "mem", "-n", "3", "-stats", "command,mem"],
                                 capture_output=True, text=True, timeout=30).stdout
    except (OSError, subprocess.SubprocessError):
        return ""
    held, listed = [], False
    for line in printed.splitlines():
        words = line.split()
        if listed and len(words) >= 2:
            # The memory last, a process's name of more than one word first.
            held.append(f"{' '.join(words[:-1])} {words[-1].rstrip('+-')}")
        elif words[:2] == ["COMMAND", "MEM"]:
            listed = True
    return ", ".join(held[:3])


def free():
    """The share of the memory free, as memory_pressure says it: 41 for
    41 %; None where it says nothing."""
    try:
        printed = subprocess.run(["memory_pressure"], capture_output=True, text=True, timeout=30).stdout
    except (OSError, subprocess.SubprocessError):
        return None
    found = re.search(r"^System-wide memory free percentage: (\d+)%", printed, re.M)
    return int(found.group(1)) if found else None


def asked(*command):
    """What COMMAND prints, stripped; "" where it cannot be run."""
    try:
        return subprocess.run(list(command), capture_output=True, text=True, timeout=30).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def mac():
    """Which Mac this is, and what it has left of its memory, "macOS 27.2.1
    (26B131), image 20261207.0423.1, 7168 MB, 3 processors, memory free
    30%", of what it can tell: GitHub names the image of its Macs in
    ImageVersion."""
    said = []
    version = asked("sw_vers", "-productVersion")
    if version:
        build = asked("sw_vers", "-buildVersion")
        said.append(f"macOS {version} ({build})" if build else f"macOS {version}")
    if os.environ.get("ImageVersion"):
        said.append(f"image {os.environ['ImageVersion']}")
    memory = asked("sysctl", "-n", "hw.memsize")
    if memory.isdigit():
        said.append(f"{int(memory) // 1048576} MB")
    processors = asked("sysctl", "-n", "hw.ncpu")
    if processors.isdigit():
        said.append(f"{processors} processors")
    share = free()
    if share is not None:
        said.append(f"memory free {share}%")
    return ", ".join(said)


def left():
    """What the Mac has left, " (memory free 41%, disk free 12.4 GB)", of
    what it says, and under LOW % of the memory free, what holds the most
    of it."""
    said = []
    free_now = free()
    if free_now is not None:
        said.append(f"memory free {free_now}%")
    try:
        said.append(f"disk free {shutil.disk_usage('.').free / 1e9:.1f} GB")
    except OSError:
        pass
    if free_now is not None and free_now < LOW:
        held = most()
        if held:
            said.append(f"the most held by {held}")
    return f" ({', '.join(said)})" if said else ""


@contextlib.contextmanager
def beating(what):
    """Prints "   still WHAT: N s" and what the Mac has left every minute,
    until the block ends."""
    since = time.monotonic()
    period = every()
    done = threading.Event()

    def beat():
        while not done.wait(period):
            line = f"   still {what}: {time.monotonic() - since:.0f} s{left()}\n"
            # The whole line at once, should the block print too.
            sys.stdout.write(line)
            sys.stdout.flush()

    thread = threading.Thread(target=beat, daemon=True)
    thread.start()
    try:
        yield
    finally:
        done.set()
        thread.join()


def main(arguments):
    if arguments[1:] == ["--mac"]:
        print(mac())
        return
    if len(arguments) < 3:
        sys.exit(f"usage: {arguments[0]} WHAT COMMAND [ARGUMENT...]\n       {arguments[0]} --mac")
    with beating(arguments[1]):
        status = subprocess.call(arguments[2:])
    # A command a signal ended, as the shell gives its status.
    sys.exit(status if status >= 0 else 128 - status)


if __name__ == "__main__":
    main(sys.argv)
