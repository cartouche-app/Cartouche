#!/bin/bash
# Research only (README.md): the harness, or the gallery's UI tests, built
# already, on one simulator as new after the other, with and without the
# services quiet.py has it start without.
#
#     run.sh harness|gallery OUT
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
mkdir -p "$2"
OUT="$(cd "$2" && pwd)"
HARNESS="$ROOT/launcher/Harness"
GALLERY="$ROOT/launcher/Gallery"
IPAD="iPad Pro 13-inch (M5)"
IPHONE="iPhone 17 Pro"

say() { echo "== $(date -u +%H:%M:%S) $*"; }

# limit SECONDS COMMAND...: ended if it takes longer, so that a simulator
# that never answers costs its phase alone.
limit() { perl -e 'alarm shift @ARGV; exec @ARGV or die "$!\n"' "$@"; }

# start NAME DEVICE HOW: a simulator as new, booted.
start() {
  name="$1"
  udid="$(xcrun simctl create "Research $name" "$2")"
  say "$name: $2 $udid, $3"
  case "$3" in
    quiet) python3 "$HARNESS/quiet.py" "$udid" ;;
    slim) python3 "$HERE/slim.py" "$udid" ;;
  esac
  local began=$SECONDS
  limit 300 xcrun simctl boot "$udid"
  limit 900 xcrun simctl bootstatus "$udid" -b >"$OUT/$name-boot.txt" 2>&1
  say "$name: booted in $((SECONDS - began)) s"
}

# What launchd left out, whether it kept to it, and the simulator gone.
finish() {
  python3 "$HARNESS/quiet.py" --check
  cp "/private/var/tmp/com.apple.CoreSimulator.SimDevice.$udid/disabled.plist" "$OUT/$name-disabled.plist" 2>/dev/null
  limit 120 xcrun simctl spawn "$udid" launchctl list >"$OUT/$name-services.txt" 2>&1
  limit 120 xcrun simctl spawn "$udid" launchctl print-disabled system >"$OUT/$name-print-disabled.txt" 2>&1
  if [ "${1:-}" = log ]; then
    limit 300 xcrun simctl spawn "$udid" log collect --output "$OUT/$name.logarchive" >"$OUT/$name-collect.txt" 2>&1
    tar -czf "$OUT/$name.logarchive.tgz" -C "$OUT" "$name.logarchive" && rm -rf "$OUT/$name.logarchive"
  fi
  limit 120 xcrun simctl shutdown "$udid"
  limit 120 xcrun simctl delete "$udid"
  say "$name: done, $SECONDS s since the start"
}

# tests FILTER XCODEBUILD'S OPTIONS...
tests() {
  local filter="$1" began=$SECONDS
  shift
  say "$name: the tests"
  limit 1500 xcodebuild test-without-building "$@" -destination "platform=iOS Simulator,id=$udid" \
    -resultBundlePath "$OUT/$name.xcresult" -parallel-testing-enabled NO -collect-test-diagnostics never \
    -test-timeouts-enabled YES 2>&1 | python3 -u "$HERE/stamp.py" "$OUT/$name-test.log" \
    | grep --line-buffered -E "$filter"
  say "$name: $((SECONDS - began)) s of tests, their start included"
}

# harness NAME DEVICE HOW [CLASS...]
harness() {
  local only=() class
  [ $SECONDS -lt "$LAST" ] || { say "$1: no time left"; return; }
  start "$1" "$2" "$3"
  shift 3
  for class in "$@"; do only+=("-only-testing:CartoucheHarnessTests/$class"); done
  tests "error:|Test Case .* failed|Executed [0-9]+ test|\*\* TEST |harness: -\[[^]]+\] took |keyboard loaded in" \
    -project "$HARNESS/CartoucheHarness.xcodeproj" -scheme CartoucheHarness \
    -derivedDataPath "$HARNESS/Build/DerivedData" -default-test-execution-time-allowance 120 \
    -maximum-test-execution-time-allowance 300 ${only[@]+"${only[@]}"}
  finish log
}

# gallery NAME HOW TEST...: as uitests.sh starts them.
gallery() {
  local how="$2" only=() test began container ready file with=()
  [ $SECONDS -lt "$LAST" ] || { say "$1: no time left"; return; }
  start "$1" "$IPHONE" "$how"
  shift 2
  began=$SECONDS
  limit 300 xcrun simctl launch "$udid" com.apple.DocumentsApp >/dev/null 2>&1
  limit 300 xcrun simctl install "$udid" "$APP"
  limit 120 xcrun simctl terminate "$udid" com.apple.DocumentsApp 2>/dev/null
  container="$(xcrun simctl get_app_container "$udid" "$BUNDLE" data)"
  ready="$container/tmp/ready-warm-up.json"
  # Until the notification service answers, once main has it (#609).
  if grep -q GalleryReadyWithIOS "$GALLERY/uitests.sh"; then with=(-GalleryReadyWithIOS 1); fi
  limit 300 xcrun simctl launch --terminate-running-process "$udid" "$BUNDLE" \
    -GalleryScreen root -GallerySetup 1 -GalleryReady warm-up ${with[@]+"${with[@]}"} >/dev/null
  say "$name: opened $((SECONDS - began)) s after the boot"
  while [ ! -f "$ready" ] && [ $((SECONDS - began)) -lt 400 ]; do sleep 1; done
  say "$name: settled $((SECONDS - began)) s after the boot"
  limit 120 xcrun simctl terminate "$udid" "$BUNDLE"
  for test in "$@"; do only+=("-only-testing:CartoucheGalleryUITests/$test"); done
  tests "^Test Case|error:|: Main thread: |notification not received|\*\* TEST " -xctestrun "$XCTESTRUN" \
    -default-test-execution-time-allowance 600 -maximum-test-execution-time-allowance 900 "${only[@]}"
  container="$(xcrun simctl get_app_container "$udid" "$BUNDLE" data)"
  for file in gallery-main-thread.txt gallery-console.txt; do
    [ -f "$container/tmp/$file" ] && mv "$container/tmp/$file" "$OUT/$name-$file"
  done
  finish
}

case "$1" in
  harness)
    LAST=3000
    IPADS=(IPadTests BehindConsoleTests)
    harness ipad-plain-1 "$IPAD" plain "${IPADS[@]}"
    harness ipad-quiet-1 "$IPAD" quiet "${IPADS[@]}"
    harness ipad-quiet-2 "$IPAD" quiet "${IPADS[@]}"
    harness ipad-plain-2 "$IPAD" plain "${IPADS[@]}"
    harness ipad-slim "$IPAD" slim "${IPADS[@]}"
    ;;
  gallery)
    LAST=4200
    XCTESTRUN="$(ls -t "$GALLERY"/Build/DerivedData/Build/Products/*.xctestrun | head -1)"
    APP="$GALLERY/Build/DerivedData/Build/Products/Debug-iphonesimulator/CartoucheGallery.app"
    BUNDLE="$(plutil -extract CFBundleIdentifier raw -o - "$APP/Info.plist")"
    # Those that held the main thread the longest from 19 to 26 December.
    HELD=(ConsoleFilesUITests/testTheConsolesFilesShowPartByPartAndGoAfterAQuestion
      GameUITests/testTheInfoOfAGameChangesAndGoesBack
      CheatsUITests/testTheFileOfAnOlderVersionSaysTheMacMakesItForThisOne
      SystemUITests/testAnotherInstalledAppOpensAndUninstallsFromTheSystemPage
      GuideUITests/testTheMacsStepOpensCartoucheCloudForAPlayerWithNoMac)
    # What the services left out might have done for a test: the Home Screen,
    # the notifications, Siri's actions.
    OTHERS=(ConsoleUITests ShortcutUITests)
    if [ -f "$GALLERY/UITests/NotificationServiceUITests.swift" ]; then OTHERS+=(NotificationServiceUITests); fi
    gallery gallery-plain-1 plain "${HELD[@]}"
    gallery gallery-quiet-1 quiet "${HELD[@]}" "${OTHERS[@]}"
    gallery gallery-quiet-2 quiet "${HELD[@]}"
    gallery gallery-plain-2 plain "${HELD[@]}"
    gallery gallery-slim slim "${HELD[@]}"
    ;;
esac
say "all done, $SECONDS s"
