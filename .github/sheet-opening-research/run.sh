# Research only (.github/sheet-opening-research): sourced by uitests.sh in
# place of its tests, with its simulator, its build and its folder.
set +e

phase() {
  xcodebuild test-without-building -xctestrun "$XCTESTRUN" \
    -destination "platform=iOS Simulator,id=$UDID" \
    -resultBundlePath "$OUT/$1.xcresult" -only-testing:"CartoucheGalleryUITests/SheetOpeningResearch/$2" \
    -test-timeouts-enabled YES -default-test-execution-time-allowance 1200 -maximum-test-execution-time-allowance 1500 \
    -parallel-testing-enabled NO -collect-test-diagnostics never 2>&1 | tee "$OUT/xcodebuild-$1.log" \
    | grep -E "RESEARCH-TEST|error:|passed|failed"
  # The tests install the gallery again, in a container of its own.
  local container
  container="$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data)"
  mkdir -p "$OUT/$1"
  for file in gallery-main-thread.txt gallery-console.txt research-looks.jsonl; do
    [ -f "$container/tmp/$file" ] && mv "$container/tmp/$file" "$OUT/$1/"
  done
  ls -la "$OUT/$1"
}

echo "== The openings timed: $((SECONDS - started)) s"
phase openings test1Openings

# The main thread looked at every 4 ms, and what the home and the sheet are
# read again for.
echo "== The looks: $((SECONDS - started)) s"
phase looks test2Looks

# The screen filmed as the sheet opens, once each way: whether its lower
# sections are seen to come.
echo "== The films: $((SECONDS - started)) s"
mkdir -p "$OUT/films"
xcrun simctl io "$UDID" recordVideo --codec h264 --force "$OUT/films/openings.mp4" >"$OUT/films/simctl.txt" 2>&1 &
FILM=$!
phase films test3Films
kill -INT "$FILM" 2>/dev/null
for _ in $(seq 1 30); do kill -0 "$FILM" 2>/dev/null || break; sleep 1; done
kill "$FILM" 2>/dev/null
ls -la "$OUT/films"

# The screens of the sheet, each as main has it, then later, on the iPad
# simulator that draws the gallery's sized scenarios (capture.sh).
echo "== The screens: $((SECONDS - started)) s"
xcrun simctl shutdown "$UDID"
RESEARCH="$(dirname "$RESEARCH_RUN")"
cp "$HERE/scenarios.json" "$OUT/scenarios.before.json"
NAMES="$(python3 "$RESEARCH/scenarios.py" "$HERE/scenarios.json")"
"$HERE/capture.sh" --built --only "$NAMES" "$OUT/screens" 2>&1 | tee "$OUT/screens.log" | tail -n 150
cp "$OUT/scenarios.before.json" "$HERE/scenarios.json"

# The console's keyboard taken, kept 0, 50 or 400 ms, then let go, eight
# times a launch: how long letting it go holds the main thread.
keyboard() {
  local name="$1" udid="$2" gap console waited
  mkdir -p "$OUT/keyboard"
  for gap in 0 50 400; do
    console="$(xcrun simctl get_app_container "$udid" "$BUNDLE" data)/tmp/gallery-console.txt"
    rm -f "$console"
    xcrun simctl launch --terminate-running-process "$udid" "$BUNDLE" -AppleLanguages "(en)" -AppleLocale en_US \
      -GalleryScreen root -GallerySetup 1 -GalleryTest 1 -GalleryOwned 0400C3F00006E000 \
      -ResearchKeyboard "$gap,$gap,$gap,$gap,$gap,$gap,$gap,$gap" >/dev/null
    waited=$SECONDS
    until grep -aq "RESEARCH .* keyboard done" "$console" 2>/dev/null || [ $((SECONDS - waited)) -gt 150 ]; do sleep 1; done
    cp "$console" "$OUT/keyboard/$name-$gap.txt"
    grep -a "RESEARCH .* keyboard" "$console" | sed "s/^/   $name /"
  done
  xcrun simctl terminate "$udid" "$BUNDLE" 2>/dev/null
}
echo "== The keyboard: $((SECONDS - started)) s"
xcrun simctl shutdown all
xcrun simctl boot "$UDID"
xcrun simctl bootstatus "$UDID" -b >/dev/null
keyboard iphone "$UDID"
xcrun simctl shutdown "$UDID"
IPAD="$(sed -n 's/^== sized scenarios: .*(\([0-9A-F-]*\))$/\1/p' "$OUT/screens.log" | tail -n 1)"
if [ -n "$IPAD" ]; then
  xcrun simctl boot "$IPAD" 2>/dev/null
  xcrun simctl bootstatus "$IPAD" -b >/dev/null
  keyboard ipad "$IPAD"
fi
echo "== Done: $((SECONDS - started)) s"
