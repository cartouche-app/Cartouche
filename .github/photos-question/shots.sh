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

# The "after" app under a bundle identifier of its own, and each picture taken
# in a fresh boot: iOS keeps an unanswered question on the screen, and an
# app's words, past its reinstall (the first run's "after" pictures showed
# the "before" question still there).
AFTER_ID=io.github.clabeuhtegrite.cartouche.photosquestion.after
plutil -replace CFBundleIdentifier -string "$AFTER_ID" "$APPS/after.app/Info.plist"
ID=io.github.clabeuhtegrite.cartouche.photosquestion
DATA="$(xcrun simctl list -j devices | python3 -c '
import json, sys
print(next(d["dataPath"] for ds in json.load(sys.stdin)["devices"].values() for d in ds if d["udid"] == sys.argv[1]))' "$UDID")"
GLOBAL="$DATA/Library/Preferences/.GlobalPreferences.plist"
# The iPhone's language, written while it is shut down, as fastlane's
# snapshot does: one boot for each picture.
speak() {
  local language=$1 locale=$2
  xcrun simctl shutdown "$UDID" 2>/dev/null || true
  mkdir -p "$(dirname "$GLOBAL")"
  python3 - "$GLOBAL" "$language" "$locale" <<'PY'
import plistlib, sys
from pathlib import Path
path, language, locale = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
data = path.read_bytes() if path.is_file() else b""
form = plistlib.FMT_BINARY if data.startswith(b"bplist") else plistlib.FMT_XML
prefs = plistlib.loads(data) if data else {}
prefs["AppleLanguages"] = [language]
prefs["AppleLocale"] = locale
path.write_bytes(plistlib.dumps(prefs, fmt=form))
PY
  xcrun simctl boot "$UDID"
  xcrun simctl bootstatus "$UDID" -b
  xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 || true
  echo "$language: $(xcrun simctl spawn "$UDID" defaults read -g AppleLanguages | tr -d '\n ')" >> "$OUT/languages.txt"
  sleep 5
}
shot() {
  local variant=$1 language=$2 id=$3
  xcrun simctl uninstall "$UDID" "$id" 2>/dev/null || true
  xcrun simctl install "$UDID" "$APPS/$variant.app"
  xcrun simctl privacy "$UDID" reset photos-add "$id" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$id" -mode system
  sleep 10
  xcrun simctl io "$UDID" screenshot "$OUT/$variant-system-$language.png"
  echo "$variant $language"
}
# A first boot, the slowest, before the pictures.
xcrun simctl boot "$UDID"
xcrun simctl bootstatus "$UDID" -b
# The "before" pictures of the first run hold (each the first question of
# a fresh boot): French again, beside its "after", then the other "after".
for picture in before:fr:fr_FR after:fr:fr_FR after:en:en_US after:es:es_ES after:de:de_DE; do
  IFS=: read -r variant language locale <<< "$picture"
  speak "$language" "$locale"
  if [ "$variant" = after ]; then shot after "$language" "$AFTER_ID"; else shot before "$language" "$ID"; fi
done
xcrun simctl shutdown "$UDID" || true
