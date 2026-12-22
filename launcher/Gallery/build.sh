#!/bin/bash
# Builds the launcher's gallery with its UI tests, once for every simulator
# of this Mac, into launcher/Gallery/Build/DerivedData: what uitests.sh tests,
# on an iPhone then on an iPad, and capture.sh takes the screenshots of.
# Needs a Mac with Xcode and XcodeGen (brew install xcodegen).
#
#     launcher/Gallery/build.sh [--pack FILE]
#     launcher/Gallery/build.sh --unpack FILE
#
# Built for the simulator each of them ran on, the gallery was built again
# for the next one, which the build before did not serve: in the iPad's UI
# tests, while the iPad booted, until GitHub's Mac was out of memory and
# GitHub cancelled the job (run 43602029480, 14 November), and before the
# screenshots. Built for any simulator, of this Mac's processor alone, the
# build is the same for each: the next finds it done, and Xcode builds again
# only what changed.
#
# The CI builds it once for a whole run, on a Mac of its own, and the Macs
# that run the UI tests and take the screenshots, nine of them, take that
# build rather than each building its own (.github/workflows/screens.yml):
# --pack puts what the build made, the gallery, its UI tests' runner and the
# .xctestrun that says how to run them (Build/DerivedData/Build/Products), in
# FILE, a tar archive, which keeps the modes of their files as an artifact of
# GitHub's alone would not; --unpack puts them back in place from FILE, on
# another Mac, building nothing, for uitests.sh --built and capture.sh
# --built.
#
# xcodebuild says nothing for minutes as it builds: heartbeat.py says every
# minute that the build goes on, and what the Mac has left.

set -euo pipefail

usage() {
  echo "usage: $0 [--pack FILE | --unpack FILE]" >&2
  exit 2
}

HERE="$(cd "$(dirname "$0")" && pwd)"
# Where Xcode puts what it built, and the .xctestrun beside.
BUILT="$HERE/Build/DerivedData/Build"

PACK=""
case "${1:-}" in
  "") [ $# -eq 0 ] || usage ;;
  --pack)
    [ $# -eq 2 ] || usage
    mkdir -p "$(dirname "$2")"
    PACK="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
    ;;
  --unpack)
    [ $# -eq 2 ] || usage
    [ -f "$2" ] || { echo "$0: no build in $2" >&2; exit 1; }
    # The build of this run alone, none of an earlier one beside it.
    rm -rf "$BUILT/Products"
    mkdir -p "$BUILT"
    tar -xf "$2" -C "$BUILT"
    for found in "$BUILT"/Products/*.xctestrun; do
      if [ -f "$found" ]; then
        echo "   the gallery built already, unpacked: $(basename "$found")"
        exit 0
      fi
    done
    echo "$0: $2 holds no .xctestrun: not a build of the gallery" >&2
    exit 1
    ;;
  *) usage ;;
esac

"$HERE/project.sh"

python3 "$HERE/heartbeat.py" "building the gallery and its UI tests" \
  xcodebuild build-for-testing -quiet -project "$HERE/CartoucheGallery.xcodeproj" -scheme CartoucheGallery \
  -destination "generic/platform=iOS Simulator" -derivedDataPath "$HERE/Build/DerivedData" ARCHS="$(uname -m)"

if [ -n "$PACK" ]; then
  tar -cf "$PACK" -C "$BUILT" Products
  echo "   packed into $PACK: $(du -h "$PACK" | cut -f1)"
fi
