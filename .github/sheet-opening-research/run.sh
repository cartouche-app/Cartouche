# Research only (.github/sheet-opening-research): sourced by uitests.sh in
# place of its tests, with its simulator, its build and its folder.
set +e
csrutil status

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

echo "== The runtime's scans: $((SECONDS - started)) s"
xcrun simctl spawn "$UDID" log stream --level debug --signpost --style ndjson \
  --predicate 'process == "CartoucheGallery" AND subsystem BEGINSWITH "com.apple.swift"' \
  >"$OUT/scans-stream.ndjson" 2>"$OUT/scans-stream.err" &
STREAM=$!
sleep 3
phase scans test2Scans
sleep 3
kill -INT "$STREAM"
sleep 1
kill "$STREAM" 2>/dev/null
wait "$STREAM" 2>/dev/null
ls -la "$OUT"/scans-stream.*
head -c 1500 "$OUT/scans-stream.err"
# And as the simulator kept them, whatever their subsystem.
xcrun simctl spawn "$UDID" log show --last 3m --signpost --info --debug --style ndjson \
  --predicate 'process == "CartoucheGallery"' >"$OUT/scans-shown.ndjson" 2>"$OUT/scans-shown.err"
ls -la "$OUT"/scans-shown.*
head -c 1500 "$OUT/scans-shown.err"

echo "== The looks: $((SECONDS - started)) s"
phase looks test3Looks
echo "== Done: $((SECONDS - started)) s"
gzip -9 "$OUT"/scans-*.ndjson
