#!/usr/bin/env bash
# Build Cartouche.ipa, unsigned, from the pinned LiveContainer and SideStore sources.
#
# Needs a Mac with Xcode (CI uses the version in .github/workflows/app.yml),
# Homebrew's ldid, the network (for the Swift packages LiveContainer and
# SideStore resolve, and LiveContainer's OpenSSL) and the submodules:
#
#     git submodule update --init --recursive
#     brew install ldid
#     app/scripts/build.sh            # writes build/app/Cartouche.ipa
#
# The submodules are never modified: app/scripts/prepare.sh copies the sources
# to build/app/work/src, applies the patches in app/patches/ and Cartouche's
# identity to the copies, and the copies are built.
#
# The built-in SideStore changes only with its own sources, and takes about
# five minutes of the build. CI keeps the one it built
# (.github/workflows/app.yml):
#
#     app/scripts/prepare.sh
#     app/scripts/build.sh --prepared --sidestore-key       # prints its key
#     app/scripts/build.sh --prepared --sidestore-cache DIR
#
# --prepared builds the sources prepare.sh left in build/app/work/src.
# --sidestore-key prints the key of the SideStore they build: a digest of its
# prepared sources (tree_digest.py), of this script, of what gathers the
# licences (app/licences), of Xcode's version and of ldid. --sidestore-cache
# DIR takes DIR/SideStore.ipa when DIR/key is that key, and otherwise builds
# SideStore and keeps it there with its key; beside it, SideStore-licences.json,
# the licences of what it is built with, which only its build's packages tell.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
APP="$(dirname "$HERE")"
ROOT="$(dirname "$APP")"
OUT="$ROOT/build/app"
PREPARED=false
PRINT_KEY=false
SIDESTORE_CACHE=""
# LiveContainer no longer carries OpenSSL as a submodule (f7965ef8, November
# 2026): its build downloads the xcframework of a release of
# krzyzanowskim/OpenSSL (.github/prepare_dependencies.sh). This build takes the
# same file, from the address the pinned LiveContainer names, and checks it
# against this SHA-256: a file changed there, or another version LiveContainer
# moves to, stops the build until it is pinned here (app/tests/test_openssl.py).
OPENSSL_URL="https://github.com/krzyzanowskim/OpenSSL/releases/download/3.6.5000/OpenSSL.xcframework.zip"
OPENSSL_SHA256="f50188506490c643715489217d32e458d06cee5579399ff616f0ce2038169fea"

usage() {
  echo "usage: $0 [--out DIR] [--prepared [--sidestore-key | --sidestore-cache DIR]]" >&2
  exit 2
}

while [ $# -gt 0 ]; do
  case "$1" in
    --out) OUT="$2"; shift 2 ;;
    --prepared) PREPARED=true; shift ;;
    --sidestore-key) PRINT_KEY=true; shift ;;
    --sidestore-cache) SIDESTORE_CACHE="$2"; shift 2 ;;
    *) usage ;;
  esac
done
if [ "$PREPARED" = false ] && { [ "$PRINT_KEY" = true ] || [ -n "$SIDESTORE_CACHE" ]; }; then usage; fi

# shellcheck source=SCRIPTDIR/../config.env
source "$APP/config.env"
# The key that signs Cartouche's releases, which the app checks before it
# installs one (docs/update-signing.md).
# shellcheck source=SCRIPTDIR/../update-signing.env
source "$APP/update-signing.env"

for tool in xcodebuild ldid clang; do
  command -v "$tool" >/dev/null || { echo "missing tool: $tool" >&2; exit 1; }
done
[ -n "$(ls -A "$APP/tools/dylibify" 2>/dev/null)" ] || {
  echo "app/tools/dylibify is empty: run git submodule update --init --recursive" >&2; exit 1; }

WORK="$OUT/work"
# The licences of what the app is built with, which its page Licences shows
# (docs/decisions/271.md).
LICENCES="$APP/licences"
if [ "$PREPARED" = true ]; then
  for project in LiveContainer SideStore; do
    [ -d "$WORK/src/$project" ] || { echo "$WORK/src/$project is missing: run app/scripts/prepare.sh first" >&2; exit 1; }
  done
else
  rm -rf "$WORK"
  "$HERE/prepare.sh" --out "$OUT"
fi

# The key of the SideStore the prepared sources build, before the build
# below touches them: what goes into it, the recipe below, what gathers its
# licences, Xcode and ldid.
sidestore_key() {
  {
    echo "Cartouche's built-in SideStore"
    shasum -a 256 < "$HERE/build.sh"
    cat "$LICENCES"/*.py "$LICENCES/works.json" "$LICENCES"/texts/* "$LICENCES"/ready-built/* | shasum -a 256
    xcodebuild -version
    shasum -a 256 < "$(command -v ldid)"
    python3 "$HERE/tree_digest.py" "$WORK/src/SideStore"
  } | shasum -a 256 | cut -c1-64
}

if [ "$PRINT_KEY" = true ]; then
  sidestore_key
  exit 0
fi

echo "== building dylibify"
clang "$APP/tools/dylibify/main.m" -framework Foundation -fobjc-arc -o "$WORK/dylibify"

KEY=""
[ -z "$SIDESTORE_CACHE" ] || KEY="$(sidestore_key)"
if [ -n "$KEY" ] && [ -s "$SIDESTORE_CACHE/SideStore.ipa" ] && [ "$(cat "$SIDESTORE_CACHE/key" 2>/dev/null)" = "$KEY" ]; then
  echo "== SideStore from $SIDESTORE_CACHE, built from these very sources (key $KEY)"
  cp "$SIDESTORE_CACHE/SideStore.ipa" "$WORK/src/SideStore/SideStore.ipa"
  cp "$SIDESTORE_CACHE/SideStore-licences.json" "$WORK/SideStore-licences.json"
else
  echo "== building SideStore"
  STARTED=$SECONDS
  (
    cd "$WORK/src/SideStore"
    rm -rf AltStore/Resources/Icons.xcassets/Modern/*
    NSUnbufferedIO=YES make -B build
    make fakesign
    make ipa
  )
  echo "== SideStore built in $((SECONDS - STARTED)) s"
  python3 "$LICENCES/collect.py" --xcode "$WORK/src/SideStore/AltStore.xcodeproj" --out "$WORK/SideStore-licences.json"
  if [ -n "$KEY" ]; then
    mkdir -p "$SIDESTORE_CACHE"
    rm -f "$SIDESTORE_CACHE/key"
    cp "$WORK/src/SideStore/SideStore.ipa" "$SIDESTORE_CACHE/SideStore.ipa"
    cp "$WORK/SideStore-licences.json" "$SIDESTORE_CACHE/SideStore-licences.json"
    echo "$KEY" > "$SIDESTORE_CACHE/key"
    echo "== SideStore kept in $SIDESTORE_CACHE (key $KEY)"
  fi
fi

echo "== LiveContainer's OpenSSL"
OPENSSL_DIR="$WORK/src/LiveContainer/Dependencies/OpenSSL.xcframework"
if [ ! -d "$OPENSSL_DIR" ]; then
  NAMED="$(grep -Eo 'https://[^ ]*/OpenSSL\.xcframework\.zip' "$WORK/src/LiveContainer/.github/prepare_dependencies.sh" || true)"
  if [ "$NAMED" != "$OPENSSL_URL" ]; then
    echo "LiveContainer downloads ${NAMED:-no OpenSSL}, not $OPENSSL_URL: pin it and its SHA-256 in app/scripts/build.sh" >&2
    exit 1
  fi
  rm -rf "$WORK/openssl"
  mkdir -p "$WORK/openssl"
  curl -fsSL --retry 3 -o "$WORK/openssl/OpenSSL.xcframework.zip" "$OPENSSL_URL"
  echo "$OPENSSL_SHA256  $WORK/openssl/OpenSSL.xcframework.zip" | shasum -a 256 -c -
  unzip -q "$WORK/openssl/OpenSSL.xcframework.zip" -d "$WORK/openssl"
  mkdir -p "$(dirname "$OPENSSL_DIR")"
  mv "$WORK/openssl/OpenSSL.xcframework" "$OPENSSL_DIR"
  rm -rf "$WORK/openssl"
fi

echo "== building LiveContainer"
STARTED=$SECONDS
(
  cd "$WORK/src/LiveContainer"
  xcodebuild archive \
    -project LiveContainer.xcodeproj \
    -scheme LiveContainer \
    -sdk iphoneos -arch arm64 \
    -configuration Release \
    -archivePath "$WORK/LiveContainer" \
    -onlyUsePackageVersionsFromResolvedFile \
    LIVECONTAINER_BUNDLE_IDENTIFIER="$CARTOUCHE_BUNDLE_ID"
)
echo "== LiveContainer built in $((SECONDS - STARTED)) s"

echo "== the licences of what it is built with"
python3 "$LICENCES/collect.py" --app iphone --xcode "$WORK/src/LiveContainer/LiveContainer.xcodeproj" \
  --with "$WORK/SideStore-licences.json" --out "$WORK/CartoucheLicences.json"

echo "== packaging"
COMMIT="$(git -C "$ROOT" rev-parse --short=7 HEAD 2>/dev/null || echo unknown)"
"$HERE/package.sh" \
  --archive "$WORK/LiveContainer.xcarchive" \
  --sidestore "$WORK/src/SideStore/SideStore.ipa" \
  --dylibify "$WORK/dylibify" \
  --resources "$WORK/src/LiveContainer/.github/sidelc" \
  --catalog "$ROOT/catalog" \
  --releases "$ROOT/app/releases" \
  --licences "$WORK/CartoucheLicences.json" \
  --bundle-id "$CARTOUCHE_BUNDLE_ID" \
  --name "$CARTOUCHE_DISPLAY_NAME" \
  --url-scheme "$CARTOUCHE_URL_SCHEME" \
  --version "$CARTOUCHE_VERSION" \
  --source-url "$CARTOUCHE_SIDESTORE_SOURCE_URL" \
  --second-source-url "$CARTOUCHE_SIDESTORE_SECOND_SOURCE_URL" \
  --covers-url "$CARTOUCHE_COVERS_URL" \
  --telemetry-url "${CARTOUCHE_TELEMETRY_URL:-}" \
  --update-key "$CARTOUCHE_UPDATE_KEY" \
  --update-backup-key "$CARTOUCHE_UPDATE_BACKUP_KEY" \
  --update-signatures "$CARTOUCHE_UPDATE_SIGNATURES" \
  --commit "$COMMIT" \
  --out "$OUT/Cartouche.ipa"

echo "== done: $OUT/Cartouche.ipa"
