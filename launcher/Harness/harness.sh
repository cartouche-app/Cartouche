#!/bin/bash
# Builds the launcher's harness (launcher/Harness) for the iOS Simulator and
# runs its tests there: the launcher's own code on top of LiveContainer, with
# test games built as nxnative builds them (Tests/HarnessIPA.swift), never a
# real game. Needs a Mac with Xcode and XcodeGen (brew install xcodegen),
# and LiveContainer's submodule (git submodule update --init app/LiveContainer).
#
#     launcher/Harness/harness.sh [--ipad] OUT [TEST...]
#
# TEST runs only those tests, as xcodebuild's -only-testing names them:
# CartoucheHarnessTests/InstallTests, or
# CartoucheHarnessTests/InstallTests/testReplacingAGameKeepsItsData.
# --ipad runs them on an iPad, the 13-inch iPad Pro, rather than an iPhone,
# for what an iPad does of a game behind the console (Tests/IPadTests.swift).
#
# OUT receives the results (CartoucheHarness.xcresult), xcodebuild's log
# (test.log), what the app wrote to its standard error (console.txt: the
# launcher's NSLog lines among them, which never go to Xcode, see
# Sources/HarnessStandardError.swift), and failures.txt, the tests that
# failed and why, which also goes to the run's summary on GitHub.
#
# LiveContainer's files the harness builds are copied as app/scripts/
# prepare.sh leaves them in Cartouche: from the submodule, with every patch
# of app/patches/livecontainer applied in name order. brand.py renames
# nothing in them. The catalogue goes in as package.sh copies it.

set -euo pipefail

DEVICE=iPhone
if [ "${1:-}" = "--ipad" ]; then
  DEVICE=iPad
  shift
fi
[ $# -ge 1 ] || { echo "usage: $0 [--ipad] OUT [TEST...]" >&2; exit 2; }
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
mkdir -p "$1"
OUT="$(cd "$1" && pwd)"
shift
BUILD="$HERE/Build"
LC="$ROOT/app/LiveContainer"
# The harness's app, as project.yml names it.
HARNESS_APP=io.github.clabeuhtegrite.cartouche.harness
# Where the simulators keep their files, the app's container among them.
SIMULATORS="$HOME/Library/Developer/CoreSimulator/Devices"

for tool in xcodebuild xcodegen tar patch python3; do
  command -v "$tool" >/dev/null || { echo "missing tool: $tool" >&2; exit 1; }
done
[ -f "$LC/LiveContainerSwiftUI/Models/LCAppModel.swift" ] || {
  echo "app/LiveContainer is empty: run git submodule update --init app/LiveContainer" >&2; exit 1; }

echo "== LiveContainer's files, with Cartouche's patches"
FILES=(
  LiveContainerSwiftUI/Models/LCAppModel.swift
  LiveContainerSwiftUI/Models/LCContainer.swift
  Resources/Localizable.xcstrings
)
rm -rf "$BUILD/CartoucheCatalog" "$BUILD/patched"
mkdir -p "$BUILD/patched" "$BUILD/LiveContainer"
(cd "$LC" && tar --exclude .git -cf - .) | (cd "$BUILD/patched" && tar -xf -)
for patch in "$ROOT"/app/patches/livecontainer/*.patch; do
  [ -e "$patch" ] || continue
  patch -s -N -t -p1 -d "$BUILD/patched" -i "$patch"
done
# Each written again only when it changed, and nothing left beside them: a
# header among them, which the harness's bridging header imported, had Xcode
# build the whole harness again in the iPad's step, which the iPhone's had
# just built, while the iPad booted: 11 minutes before its first line, 5 on
# the iPhone (run 43578975230).
for file in "${FILES[@]}"; do
  if ! cmp -s "$BUILD/patched/$file" "$BUILD/LiveContainer/$file"; then
    mkdir -p "$BUILD/LiveContainer/$(dirname "$file")"
    cp "$BUILD/patched/$file" "$BUILD/LiveContainer/$file"
  fi
done
(cd "$BUILD/LiveContainer" && find . -type f) | while IFS= read -r found; do
  case " ${FILES[*]} " in
    *" ${found#./} "*) ;;
    *) rm -f "$BUILD/LiveContainer/${found#./}" ;;
  esac
done
rm -rf "$BUILD/patched"

echo "== the catalogue"
mkdir -p "$BUILD/CartoucheCatalog/games"
cp "$ROOT/catalog/devices.json" "$ROOT/catalog/nxnative.json" "$ROOT/catalog/covers.json" "$BUILD/CartoucheCatalog/"
cp "$ROOT"/catalog/games/*.json "$BUILD/CartoucheCatalog/games/"

(cd "$HERE" && xcodegen generate --quiet)

# The iPhone the tests run on: an iPhone 17 Pro with the newest iOS of this
# Xcode, created if there is none, or else the newest iPhone that iOS runs;
# with --ipad, a 13-inch iPad Pro (M5), or else the newest iPad.
UDID="$(HARNESS_DEVICE="$DEVICE" python3 - <<'PY'
import json, os, subprocess, sys

def listing(*args):
    return json.loads(subprocess.run(["xcrun", "simctl", "list", "-j", *args], check=True,
                                     capture_output=True, text=True).stdout)

def release(runtime):
    try:
        return tuple(int(n) for n in runtime.get("version", "0").split("."))
    except ValueError:
        return (0,)

runtimes = [r for r in listing("runtimes")["runtimes"]
            if r.get("isAvailable", True) and r.get("platform", "iOS") == "iOS"]
if not runtimes:
    sys.exit("no iOS runtime")
runtime = max(runtimes, key=lambda r: (release(r), -len(r["identifier"])))
family = os.environ.get("HARNESS_DEVICE", "iPhone")
preferred = {"iPhone": "iPhone 17 Pro", "iPad": "iPad Pro 13-inch (M5)"}[family]
models = [t for t in runtime.get("supportedDeviceTypes", []) if t.get("productFamily", family) == family
          and t.get("name", "").startswith(family)]
wanted = next((t for t in models if t["name"] == preferred), models[-1] if models else None)
if wanted is None:
    sys.exit(f"{runtime['identifier']} runs no {family}")
for device in listing("devices", "available")["devices"].get(runtime["identifier"], []):
    if device.get("deviceTypeIdentifier") == wanted["identifier"]:
        print(device["udid"])
        break
else:
    print(subprocess.run(["xcrun", "simctl", "create", "Cartouche Harness " + wanted["name"], wanted["identifier"],
                          runtime["identifier"]], check=True, capture_output=True, text=True).stdout.strip())
print(f"   {wanted['name']}, iOS {runtime.get('version', '?')} ({runtime.get('buildversion', '?')})", file=sys.stderr)
PY
)"

# On the CI's Macs, the simulator starts without iOS's widgets, wallpapers
# and push service, behind which its keyboard waited there (quiet.py). Not on
# yours, whose simulator would start without them until you delete it.
if [ -n "${CI:-}" ]; then
  python3 "$HERE/quiet.py" "$UDID" || echo "::warning::the simulator starts with every service of iOS's: quiet.py failed"
fi

VERSION="$(sed -n 's/^CARTOUCHE_VERSION=//p' "$ROOT/app/config.env")"
ONLY=()
for test in "$@"; do
  ONLY+=("-only-testing:$test")
done

echo "== building the harness and running its tests"
rm -rf "$OUT/CartoucheHarness.xcresult"
# xcodebuild's whole log goes to test.log, its errors, the tests' results,
# what the harness says of a test that took long and what iPadOS made of the
# game's screen to the screen. Its own status is the script's.
#
# That leaves the step without a word for minutes: 5 on the iPhone and 11 on
# the iPad before its first line, in run 43578975230. The iPad's was taken
# for a stuck run and cancelled by hand, 10 minutes in (#175, run
# 43574954111, 14 November). So a line every minute says that it goes on,
# beside test.log and the filter, until xcodebuild ends, as launcher/Gallery/
# heartbeat.py says it of the gallery's builds, with what the Mac has left of
# its memory (memory_pressure) and disk: runs went on being cancelled in
# their iPad step that morning, lines or not, by no one known.
# Under 30 % of the memory free, it names the three processes that hold the
# most of it, as top says them, as heartbeat.py does: the iPad's step was
# cancelled on GitHub's Macs once the memory free fell from about 55 % to 9
# or 11 % as its tests began, and a line came 180 to 290 s late (runs
# 46565777833 and 46603328306, 1 December); the iPhone's main thread was
# held up 1.5 s in madvise as it fell to 20 % (run 46610541336).
# It also names the test that runs, which Xcode's log does not: as
# HarnessCase writes it in the app's container (Sources/HarnessRunning.swift),
# GitHub's log keeping it when it cancels the job. The memory free fell from
# 48 to 20 % within a minute, 2.9 GB of it held by SimRenderServer, some time
# among the last 60 tests on the iPhone (run 46614209630). It finds the
# container where the simulator keeps it, never asking simctl, which waits
# while xcodebuild boots the simulator: asked, it left the step without a
# line for 5 min 38 s (run 46679628522).
# HEARTBEAT_SECONDS sets another time, for the tests
# (launcher/Gallery/test_heartbeat.py).
most_memory() {
  top -l 1 -o mem -n 3 -stats command,mem 2>/dev/null | awk '
    listed && NF >= 2 { mem = $NF; sub(/[+-]$/, "", mem); $NF = ""; sub(/ +$/, "")
                        held = held (held == "" ? "" : ", ") $0 " " mem; if (++n == 3) exit }
    $1 == "COMMAND" && $2 == "MEM" { listed = 1 }
    END { print held }'
}
heartbeat() {
  local since=$SECONDS free disk said held file running asked=""
  while sleep "${HEARTBEAT_SECONDS:-60}" >/dev/null 2>&1 && kill -0 $$ 2>/dev/null; do
    free="$(memory_pressure 2>/dev/null | sed -n 's/^System-wide memory free percentage: \([0-9]*%\).*/\1/p')"
    disk="$(df -Pk . 2>/dev/null | awk 'NR == 2 { printf "%.1f GB", $4 * 1024 / 1e9 }')"
    said=""
    if [ -n "$free" ]; then said="memory free $free"; fi
    if [ -n "$disk" ]; then said="${said:+$said, }disk free $disk"; fi
    if [ -n "$free" ] && [ "${free%\%}" -lt 30 ]; then
      held="$(most_memory)"
      if [ -n "$held" ]; then said="$said, the most held by $held"; fi
    fi
    # In the app's container, once xcodebuild has installed it.
    running=""
    for file in "$SIMULATORS/$UDID"/data/Containers/Data/Application/*/Library/Logs/running.txt; do
      if [ -s "$file" ]; then running="$(head -c 300 "$file" 2>/dev/null | tr -d '\n' || true)"; fi
    done
    if [ -n "$running" ]; then said="${said:+$said; }during $running"; fi
    echo "   still building the harness and running its tests: $((SECONDS - since)) s${said:+ ($said)}"
    # Once a test runs, iOS has started: whether without what quiet.py leaves
    # out. Beside these lines, as the Mac may take minutes to say what runs
    # on it: asked between two of them while the simulator booted, it left the
    # step without a line for 2 min 33 s (run 52016318095).
    if [ -n "${CI:-}" ] && [ -n "$running" ] && [ -z "$asked" ]; then
      asked=yes
      python3 "$HERE/quiet.py" --check &
    fi
  done
}
heartbeat 2>/dev/null &
HEARTBEAT=$!
set +e
# Built for any simulator, of this Mac's processor alone, then tested on
# this one: the iPad's step finds the iPhone's build done, which a build for
# the iPhone's simulator alone was not. xcodebuild boots the simulator for
# the tests, once the build is done.
{
  xcodebuild build-for-testing \
    -project "$HERE/CartoucheHarness.xcodeproj" \
    -scheme CartoucheHarness \
    -destination "generic/platform=iOS Simulator" \
    -derivedDataPath "$BUILD/DerivedData" \
    ARCHS="$(uname -m)" \
    MARKETING_VERSION="$VERSION" &&
    xcodebuild test-without-building \
      -project "$HERE/CartoucheHarness.xcodeproj" \
      -scheme CartoucheHarness \
      -destination "platform=iOS Simulator,id=$UDID" \
      -derivedDataPath "$BUILD/DerivedData" \
      -resultBundlePath "$OUT/CartoucheHarness.xcresult" \
      -parallel-testing-enabled NO \
      -test-timeouts-enabled YES \
      -default-test-execution-time-allowance 120 \
      -maximum-test-execution-time-allowance 300 \
      ${ONLY[@]+"${ONLY[@]}"}
} 2>&1 | tee "$OUT/test.log" | grep -E --line-buffered \
  "error:|Test Case .* (passed|failed)|Executed [0-9]+ test|\*\* (BUILD|TEST) |harness: -\[[^]]+\] took |harness: iPadOS "
STATUSES=("${PIPESTATUS[@]}")
kill "$HEARTBEAT" 2>/dev/null
wait "$HEARTBEAT" 2>/dev/null
set -e
STATUS="${STATUSES[0]}"

# What the app wrote to its standard error, from its container. simctl says
# where that is while the simulator runs. On the CI's Macs, xcodebuild boots
# it for the tests, and once they are done simctl says nothing: no run kept a
# console.txt. The container is still where the simulator keeps it, as the
# heartbeat finds running.txt.
rm -f "$OUT/console.txt"
DATA="$(xcrun simctl get_app_container "$UDID" "$HARNESS_APP" data 2>/dev/null || true)"
for data in "${DATA:-none}" "${SIMULATORS:-}/$UDID"/data/Containers/Data/Application/*; do
  if cp "$data/Library/Logs/console.txt" "$OUT/console.txt" 2>/dev/null; then break; fi
done
[ -f "$OUT/console.txt" ] ||
  echo "::warning::no console.txt: what the app wrote to its standard error is in no container of the simulator's"

# The simulator off, as uitests.sh and capture.sh leave theirs: the iPad's
# tests run next on the same Mac, which would otherwise hold this iPhone's
# simulator beside the iPad's. On 14 November runs on GitHub's Macs were
# cancelled in their iPad step, by no one known, some on a Mac slow to answer
# even once cancelled (heartbeat above).
xcrun simctl shutdown "$UDID" 2>/dev/null || true

# The tests that failed and why, from the results; when xcodebuild failed
# with no test that failed, as when the build did, its errors in the log.
python3 - "$OUT" "$STATUS" "$DEVICE" <<'PY' || true
import json, re, subprocess, sys
from pathlib import Path

out = Path(sys.argv[1])
status = int(sys.argv[2])
device = sys.argv[3]
lines = []
note = ""
try:
    tree = json.loads(subprocess.run(["xcrun", "xcresulttool", "get", "test-results", "tests", "--path",
                                      str(out / "CartoucheHarness.xcresult")],
                                     check=True, capture_output=True, text=True).stdout)

    def walk(node, suite=""):
        kind = node.get("nodeType", "")
        if kind == "Test Case" and node.get("result") == "Failed":
            lines.append(f"{suite}/{node.get('name', '?')}")
            for child in node.get("children", []):
                if child.get("nodeType") == "Failure Message":
                    lines.append("    " + child.get("name", ""))
        for child in node.get("children", []):
            walk(child, node.get("name", suite) if kind == "Test Suite" else suite)

    for node in tree.get("testNodes", []):
        walk(node)
except Exception as error:
    note = f" (no results to read: {error})"
if status != 0 and not lines:
    log = (out / "test.log").read_text(errors="replace") if (out / "test.log").exists() else ""
    found = [line for line in log.splitlines() if re.search(r": error: |Test Case .* failed", line)]
    lines = [f"xcodebuild failed with status {status}{note}, from test.log:"] + list(dict.fromkeys(found))[:100]
(out / "failures.txt").write_text("\n".join(lines) + ("\n" if lines else ""))
if lines:
    print("== failed")
    print("\n".join(lines))
summary = Path(__import__("os").environ.get("GITHUB_STEP_SUMMARY", "/dev/null"))
with summary.open("a") as file:
    if lines:
        file.write(f"### Harness tests that failed on the {device}\n\n```\n" + "\n".join(lines) + "\n```\n")
    else:
        file.write(f"No harness test failed on the {device}.\n")
PY

# A run that tested nothing has not passed, though nothing failed in it: the
# iPad's tests skip themselves anywhere but on an iPad, and -only-testing
# runs nothing, and passes, for a class that no longer exists
# (.github/test-counts/count_tests.py).
if ! python3 "$ROOT/.github/test-counts/count_tests.py" --name "The harness's tests on the $DEVICE" \
  --xcresult "$OUT/CartoucheHarness.xcresult" && [ "$STATUS" -eq 0 ]; then
  STATUS=1
fi

exit "$STATUS"
