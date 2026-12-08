#!/bin/bash
# Screenshots of the question iOS asks before an app first adds a picture to
# Photos, on an iPhone 17 Pro in the Simulator, in English, French, Spanish
# and German: with LiveContainer's words, as LiveProcess has them in
# Cartouche 0.20.0 (before), and with Cartouche's, which
# app/scripts/game_questions.py writes into LiveProcess (after). For the pull
# request's review alone, removed before it opens. Usage: shots.sh OUT
set -euo pipefail
OUT="$(mkdir -p "$1" && cd "$1" && pwd)"
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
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
print(subprocess.run(["xcrun", "simctl", "create", "Photos question", wanted["identifier"], runtime["identifier"]],
                     check=True, capture_output=True, text=True).stdout.strip())
PY
)"
DERIVED="$OUT/../derived"
xcodebuild -project "$HERE/PhotosQuestion.xcodeproj" -scheme PhotosQuestion -configuration Debug \
  -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath "$DERIVED" build -quiet
BUILT="$(find "$DERIVED/Build/Products" -name PhotosQuestion.app -maxdepth 3 | head -1)"

# Before: as LiveProcess is in Cartouche 0.20.0, LiveContainer's words in the
# Info.plist alone, and the four localizations Cartouche gave it holding the
# Bluetooth question's words alone.
APPS="$OUT/../apps"
rm -rf "$APPS" && mkdir -p "$APPS"
cp -R "$BUILT" "$APPS/before.app"
python3 - "$APPS/before.app" "$ROOT/app/scripts" <<'PY'
import plistlib, sys
from pathlib import Path
app = Path(sys.argv[1])
sys.path.insert(0, sys.argv[2])
import game_questions
for name in ("en", "fr", "es", "de"):
    (app / f"{name}.lproj").mkdir()
    (app / f"{name}.lproj" / "InfoPlist.strings").write_bytes(plistlib.dumps(
        {game_questions.BLUETOOTH: game_questions.words(game_questions.BLUETOOTH, name)}))
PY
# After: what package.sh does to LiveProcess now.
cp -R "$APPS/before.app" "$APPS/after.app"
python3 "$ROOT/app/scripts/game_questions.py" "$APPS/after.app"
for variant in before after; do
  echo "== $variant"
  plutil -p "$APPS/$variant.app/Info.plist" | grep -E "NSPhotoLibrary|CFBundleDisplayName" || true
  for name in en fr es de; do plutil -p "$APPS/$variant.app/$name.lproj/InfoPlist.strings"; done
done > "$OUT/bundles.txt"

ID=io.github.clabeuhtegrite.cartouche.photosquestion
speak() {
  local language=$1 locale=$2
  xcrun simctl shutdown "$UDID" 2>/dev/null || true
  xcrun simctl boot "$UDID"
  xcrun simctl bootstatus "$UDID" -b
  xcrun simctl spawn "$UDID" defaults write -g AppleLanguages -array "$language"
  xcrun simctl spawn "$UDID" defaults write -g AppleLocale -string "$locale"
  xcrun simctl shutdown "$UDID"
  xcrun simctl boot "$UDID"
  xcrun simctl bootstatus "$UDID" -b
  xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 || true
  sleep 5
}
shot() {
  local variant=$1 language=$2
  xcrun simctl uninstall "$UDID" "$ID" 2>/dev/null || true
  xcrun simctl install "$UDID" "$APPS/$variant.app"
  xcrun simctl privacy "$UDID" reset photos-add "$ID" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$ID" -mode system
  sleep 8
  xcrun simctl io "$UDID" screenshot "$OUT/$variant-system-$language.png"
  xcrun simctl terminate "$UDID" "$ID" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$ID" -mode words
  sleep 4
  xcrun simctl io "$UDID" screenshot "$OUT/$variant-words-$language.png"
  xcrun simctl terminate "$UDID" "$ID" 2>/dev/null || true
  echo "$variant $language"
}
for pair in en:en_US fr:fr_FR es:es_ES de:de_DE; do
  language="${pair%%:*}"
  speak "$language" "${pair#*:}"
  for variant in before after; do
    shot "$variant" "$language"
  done
done
xcrun simctl spawn "$UDID" log show --last 30m --predicate 'eventMessage CONTAINS "photos-question"' --style compact > "$OUT/log.txt" 2>&1 || true
xcrun simctl shutdown "$UDID" || true
