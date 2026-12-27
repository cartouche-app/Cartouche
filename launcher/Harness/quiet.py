"""Has a simulator start without what iOS starts there for itself and no
test looks at: its widgets, its lock screen's wallpapers and its push
service.

    python3 launcher/Harness/quiet.py UDID

before that simulator boots, and as its tests run

    python3 launcher/Harness/quiet.py --check

which says that iOS runs there without them, or warns of those that run all
the same. Nothing while no simulator of this Mac runs.

iOS starts a simulator's programs one after the other, through
RunningBoard, and on a busy Mac one that is slow to start holds all those
behind it: a widget of News for 37.9 s, with the keyboard's program behind
it, as the console let the keyboard go, which held Cartouche's main thread
25.6 s (run 51655034429, 24 December); a wallpaper for 21.5 s, and the main
thread 24.5 s (run 50638900297, 20 December). In the eight runs whose log
of the simulator was kept from 13 to 25 December, 143 to 270 programs
started in some ten minutes, nine out of ten of them a widget or a lock
screen's wallpaper, and so were the ten that took 5 s or more once the
simulator had booted. The push service never reaches Apple from GitHub's
Macs, virtual machines its servers turn away, and asks again 7 to 10 times
a second for as long as the simulator runs.

From the boot to the first test, the three take a third of what the Mac
does, most of it as iOS starts (run 51966993424): stopped once it has, they
have taken it already. So launchd, which starts the simulator's services,
never starts them. It is a program of the Mac's, and reads as it starts
which services to leave out, in a file it keeps beside its log, where
`launchctl disable` has it write them. Apple says nothing of that file:
should an Xcode's launchd read another some day, the simulator starts as it
comes, and --check says so in the run's summary.

The file stays until the simulator is deleted, even as it is erased:
harness.sh asks for this on the CI's Macs alone.
"""

import os
import plistlib
import subprocess
import sys
from pathlib import Path

SERVICES = {
    "com.apple.chronod": "widgets",
    "com.apple.PosterBoard": "lock screen's wallpapers",
    "com.apple.apsd": "push service",
}

# Where each simulator's launchd has its folder; elsewhere for the tests
# (app/tests/test_harness_quiet.py).
FOLDERS = Path(os.environ.get("SIMULATORS_LAUNCHD", "/private/var/tmp"))


def leave_out(udid):
    """The simulator UDID starts without SERVICES, from its next boot on."""
    file = FOLDERS / f"com.apple.CoreSimulator.SimDevice.{udid}" / "disabled.plist"
    file.parent.mkdir(mode=0o700, exist_ok=True)
    # iOS has launchd write some of its own there.
    kept = plistlib.loads(file.read_bytes()) if file.exists() else {}
    file.write_bytes(plistlib.dumps({**kept, **dict.fromkeys(SERVICES, True)}))


def started():
    """Those of SERVICES that run in a simulator of this Mac, not in macOS,
    which has some of the same names; None while no simulator runs."""
    programs = subprocess.run(["ps", "-Ao", "comm="], check=True, capture_output=True, text=True,
                              errors="replace").stdout.splitlines()
    of_ios = [program for program in programs if "/RuntimeRoot/" in program]
    if not of_ios:
        return None
    return [service for service in SERVICES
            if any(program.endswith("/" + service.rsplit(".", 1)[1]) for program in of_ios)]


def named(services):
    return " and ".join("its " + SERVICES[service] for service in services)


def main(arguments):
    if len(arguments) != 1:
        sys.exit("usage: quiet.py UDID | --check")
    if arguments != ["--check"]:
        leave_out(arguments[0])
        return
    services = started()
    if services:
        print(f"::warning::iOS started {named(services)} in the simulator all the same ({', '.join(services)}): "
              "its launchd no longer reads what quiet.py writes")
    elif services is not None:
        print(f"   iOS runs in the simulator without {named(SERVICES)}")


if __name__ == "__main__":
    main(sys.argv[1:])
