#!/bin/bash
# Screenshots of nxnative's gear menu, and of its Touch controls menu, on an
# iPhone 17 Pro in the Simulator, with main's texts and with this branch's,
# in French, Spanish and German. For this branch's pull request alone,
# removed before it opens. Usage: shots.sh OUT
set -euo pipefail
OUT="$(mkdir -p "$1" && cd "$1" && pwd)"
HERE="$(cd "$(dirname "$0")" && pwd)"
(cd "$HERE" && xcodegen generate --quiet)
UDID="$(python3 - <<'PY'
import json, subprocess
def listing(*args):
    return json.loads(subprocess.run(["xcrun", "simctl", "list", "-j", *args], check=True, capture_output=True, text=True).stdout)
def release(r):
    try:
        return tuple(int(n) for n in r.get("version", "0").split("."))
    except ValueError:
        return (0,)
runtimes = [r for r in listing("runtimes")["runtimes"] if r.get("isAvailable", True) and r.get("platform", "iOS") == "iOS"]
runtime = max(runtimes, key=lambda r: (release(r), -len(r["identifier"])))
models = [t for t in runtime.get("supportedDeviceTypes", []) if t.get("name", "").startswith("iPhone")]
wanted = next((t for t in models if t["name"] == "iPhone 17 Pro"), models[-1])
print(subprocess.run(["xcrun", "simctl", "create", "Menu screens", wanted["identifier"], runtime["identifier"]],
                     check=True, capture_output=True, text=True).stdout.strip())
PY
)"
xcodebuild -project "$HERE/MenuScreens.xcodeproj" -scheme MenuScreens -configuration Debug \
  -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath "$OUT/../derived" build -quiet
APP="$(find "$OUT/../derived/Build/Products" -name MenuScreens.app -maxdepth 3 | head -1)"
xcrun simctl boot "$UDID"
xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 || true
xcrun simctl install "$UDID" "$APP"
ID=io.github.clabeuhtegrite.cartouche.menuscreens
shot() {
  local show=$1 table=$2 language=$3
  xcrun simctl terminate "$UDID" "$ID" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$ID" -show "$show" -table "$table" -texts "$language" -AppleLanguages "($language)" -AppleLocale "$language"
  sleep 6
  xcrun simctl io "$UDID" screenshot "$OUT/$show-$table-$language.png"
  echo "$show-$table-$language.png"
}
for language in fr es de; do
  for show in menu touch; do
    shot "$show" main "$language"
    shot "$show" branch "$language"
  done
done
shot menu branch en
xcrun simctl spawn "$UDID" log show --last 10m --predicate 'eventMessage CONTAINS "menu-screens"' --style compact > "$OUT/log.txt" 2>&1 || true
xcrun simctl shutdown "$UDID" || true
