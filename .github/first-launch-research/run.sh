# Research only (.github/first-launch-research/README.md): sourced by
# uitests.sh in place of its tests, with its simulator, its build, its first
# launch made and its folder.
set +eu
RESEARCH="$(dirname "$RESEARCH_RUN")"

# The tests named, with the badge cleared as main has it (1) or as the
# branch does (0), then what the gallery wrote.
tests() {
  local name="$1" main="$2" only test began=$SECONDS container
  shift 2
  only=()
  [ $((SECONDS - started)) -lt 4800 ] || { echo "== RESEARCH $name: no time left"; return; }
  for test in "$@"; do only+=("-only-testing:CartoucheGalleryUITests/$test"); done
  echo "== RESEARCH $name: the tests, the badge on the main thread: $main"
  TEST_RUNNER_RESEARCH_BADGE_ON_MAIN="$main" xcodebuild test-without-building -xctestrun "$XCTESTRUN" \
    -destination "platform=iOS Simulator,id=$UDID" -resultBundlePath "$OUT/$name.xcresult" "${only[@]}" \
    -test-timeouts-enabled YES -default-test-execution-time-allowance 600 -maximum-test-execution-time-allowance 900 \
    -parallel-testing-enabled NO -collect-test-diagnostics never 2>&1 | python3 -u "$RESEARCH/stamp.py" "$OUT/xcodebuild-$name.log" \
    | grep --line-buffered -E "^Command line|^Test Case|error:|: Main thread: |notification not received"
  echo "   RESEARCH $name: $((SECONDS - began)) s of tests"
  container="$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data)"
  for file in gallery-main-thread.txt gallery-console.txt; do
    [ -f "$container/tmp/$file" ] && mv "$container/tmp/$file" "$OUT/$name-$file"
  done
}

# The simulator as new, started, and the gallery opened once with the
# options given, until it says it has settled.
fresh() {
  local name="$1" began container ready
  shift
  [ $((SECONDS - started)) -lt 4500 ] || return
  echo "== RESEARCH $name: the simulator as new"
  xcrun simctl shutdown "$UDID"
  xcrun simctl erase "$UDID"
  began=$SECONDS
  xcrun simctl boot "$UDID"
  xcrun simctl bootstatus "$UDID" -b >/dev/null
  echo "   RESEARCH $name: booted in $((SECONDS - began)) s"
  began=$SECONDS
  xcrun simctl launch "$UDID" com.apple.DocumentsApp >/dev/null 2>&1
  xcrun simctl install "$UDID" "$APP"
  xcrun simctl terminate "$UDID" com.apple.DocumentsApp 2>/dev/null
  container="$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data)"
  ready="$container/tmp/ready-warm-up.json"
  rm -f "$ready"
  xcrun simctl launch --terminate-running-process "$UDID" "$BUNDLE" \
    -GalleryScreen root -GallerySetup 1 -GalleryReady warm-up "$@" >/dev/null
  echo "   RESEARCH $name: opened $((SECONDS - began)) s after the boot"
  while [ ! -f "$ready" ] && [ $((SECONDS - began)) -lt 400 ]; do sleep 1; done
  echo "   RESEARCH $name: settled $((SECONDS - began)) s after the boot"
  xcrun simctl terminate "$UDID" "$BUNDLE"
  echo "   RESEARCH $name: closed $((SECONDS - began)) s after the boot"
}

FIRST=(ConsoleFilesUITests/testTheConsolesFilesShowPartByPartAndGoAfterAQuestion
  GameUITests/testTheInfoOfAGameChangesAndGoesBack)
STOPPED=NotificationServiceUITests/testTheConsoleAnswersWhileIOSsNotificationServiceDoesNot

tests waited-1 0 "${FIRST[@]}"
tests stopped-1 0 "$STOPPED"
tests stopped-2 0 "$STOPPED"
tests stopped-main-1 1 "$STOPPED"
tests stopped-3 0 "$STOPPED" ConsoleUITests/testTheSystemPageOpensAndCloses
fresh early-1
tests early-1 0 "${FIRST[@]}" "$STOPPED"
fresh main-1 -GalleryReadyWithIOS 1 -ResearchBadgeOnMain 1
tests main-1 1 "${FIRST[@]}"
fresh waited-2 -GalleryReadyWithIOS 1
tests waited-2 0 "${FIRST[@]}" "$STOPPED"
fresh early-2
tests early-2 0 "${FIRST[@]}" "$STOPPED"
tests stopped-main-2 1 "$STOPPED"
echo "== RESEARCH done: $((SECONDS - started)) s"
