#!/bin/bash
# Makes Cartouche.app, the Mac's Cartouche, in DESTINATION (builder/mac/build by default):
# the SwiftUI app built for Apple silicon, the builder's engine (the Python
# package cartouche_builder, which the app runs) and the covers list in its
# resources, with the catalogue and the words of Cartouche's console, the
# licences of what it is built with (app/licences), its icon, its Info.plist,
# cartouche-signer in its Helpers (signer/, which renews Cartouche on the
# iPhone from this Mac), and its ad hoc signature.
#
#   builder/mac/bundle.sh [DESTINATION]
#
# The version is the builder's (builder/pyproject.toml); the telemetry
# server is Cartouche's (app/config.env), the key its updates are signed with
# too (app/update-signing.env). Needs Xcode's Swift, Rust's cargo,
# Python 3, and macOS's sips, iconutil and codesign.

set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
builder=$(dirname "$here")
root=$(dirname "$builder")
destination=${1:-"$here/build"}
app="$destination/Cartouche.app"

version=$(sed -n 's/^version = "\(.*\)"$/\1/p' "$builder/pyproject.toml")
[ -n "$version" ] || { echo "bundle.sh: no version in builder/pyproject.toml" >&2; exit 1; }
telemetry=$(sed -n 's/^CARTOUCHE_TELEMETRY_URL=//p' "$root/app/config.env")
# The public half of the key that signs the project's releases, the backup
# key's, whose signature the updater takes too, and what to do with a release
# without a signature (app/update-signing.env, docs/update-signing.md): the
# updater checks its disk image's (Updater.swift).
update_key=$(sed -n 's/^CARTOUCHE_UPDATE_KEY=//p' "$root/app/update-signing.env")
update_backup_key=$(sed -n 's/^CARTOUCHE_UPDATE_BACKUP_KEY=//p' "$root/app/update-signing.env")
update_signatures=$(sed -n 's/^CARTOUCHE_UPDATE_SIGNATURES=//p' "$root/app/update-signing.env")
[[ "$update_key" =~ ^[A-Za-z0-9+/]{43}=$ ]] || { echo "bundle.sh: no public key in app/update-signing.env" >&2; exit 1; }
[[ "$update_backup_key" =~ ^[A-Za-z0-9+/]{43}=$ && "$update_backup_key" != "$update_key" ]] ||
  { echo "bundle.sh: no backup key of its own in app/update-signing.env" >&2; exit 1; }
case "$update_signatures" in
  accept|require) ;;
  *) echo "bundle.sh: CARTOUCHE_UPDATE_SIGNATURES is neither accept nor require in app/update-signing.env" >&2; exit 1 ;;
esac

swift build -c release --arch arm64 --package-path "$here"
binary="$(swift build -c release --arch arm64 --package-path "$here" --show-bin-path)/CartoucheBuilder"

# cartouche-signer, for Apple silicon too (signer/build.sh), with the licences
# of its crates beside it; or the one CARTOUCHE_SIGNER_BINARY names, built so
# already (the Builder workflow builds it on a Mac of its own).
signer="${CARTOUCHE_SIGNER_BINARY:-}"
if [ -z "$signer" ]; then
  signer="$("$here/signer/build.sh")"
fi
if [ "$(lipo -archs "$signer")" != arm64 ]; then
  echo "bundle.sh: $signer is not cartouche-signer for Apple silicon" >&2
  exit 1
fi

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/engine" "$app/Contents/Resources/en.lproj" "$app/Contents/Resources/fr.lproj" \
  "$app/Contents/Resources/es.lproj" "$app/Contents/Resources/de.lproj"
cp "$binary" "$app/Contents/MacOS/Cartouche"
mkdir -p "$app/Contents/Helpers"
install -m 755 "$signer" "$app/Contents/Helpers/cartouche-signer"
cp -R "$builder/cartouche_builder" "$app/Contents/Resources/engine/"
find "$app/Contents/Resources/engine" -name __pycache__ -type d -prune -exec rm -rf {} +
cp "$root/catalog/covers.json" "$app/Contents/Resources/covers.json"
# The words of the app's windows (Sources/BuilderKit/L10n.swift).
cp "$here/Resources/Mac.xcstrings" "$app/Contents/Resources/Mac.xcstrings"

# Cartouche's console (Sources/CartoucheConsole): nxnative's games, the game
# sheets and the device profiles it reads, as the iPhone's app has them
# (app/scripts/package.sh), and its words in each language, the launcher's
# with the Mac's over them (console/strings.py).
mkdir -p "$app/Contents/Resources/CartoucheCatalog/games"
cp "$root/catalog/devices.json" "$root/catalog/nxnative.json" "$root/catalog/covers.json" "$app/Contents/Resources/CartoucheCatalog/"
cp "$root"/catalog/games/*.json "$app/Contents/Resources/CartoucheCatalog/games/"
python3 "$here/console/strings.py" "$root/launcher/Sources/Cartouche.xcstrings" "$here/console/Console.xcstrings" \
  "$app/Contents/Resources" >/dev/null

# The free software the app is built with, with the text of each licence,
# which the System page's Licences shows (launcher/Sources/CartoucheLicences.swift).
python3 "$root/app/licences/collect.py" --app mac --swift "$here/.build" \
  --with "$(dirname "$signer")/cartouche-signer-licences.json" --out "$app/Contents/Resources/CartoucheLicences.json"

# The icon, from macOS's variant of Cartouche's (app/icon/make_icon.py).
icons=$(mktemp -d)
trap 'rm -rf "$icons"' EXIT
mkdir "$icons/AppIcon.iconset"
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" "$here/Resources/AppIcon1024.png" --out "$icons/AppIcon.iconset/icon_${size}x${size}.png" >/dev/null
  double=$((size * 2))
  sips -z "$double" "$double" "$here/Resources/AppIcon1024.png" --out "$icons/AppIcon.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$icons/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"

cat >"$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleLocalizations</key>
  <array>
    <string>en</string>
    <string>fr</string>
    <string>es</string>
    <string>de</string>
  </array>
  <key>CFBundleDisplayName</key>
  <string>Cartouche</string>
  <key>CFBundleName</key>
  <string>Cartouche</string>
  <key>CFBundleExecutable</key>
  <string>Cartouche</string>
  <key>CFBundleIdentifier</key>
  <string>io.github.clabeuhtegrite.cartouche-builder</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>$version</string>
  <key>CFBundleVersion</key>
  <string>$version</string>
  <key>LSMinimumSystemVersion</key>
  <string>26.0</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.utilities</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
  <key>NSHumanReadableCopyright</key>
  <string>Cartouche, AGPL-3.0</string>
  <key>NSBonjourServices</key>
  <array>
    <string>_cartouche._tcp</string>
    <string>_smb._tcp</string>
  </array>
  <key>CartoucheTelemetryURL</key>
  <string>$telemetry</string>
  <key>CartoucheUpdateKey</key>
  <string>$update_key</string>
  <key>CartoucheUpdateBackupKey</key>
  <string>$update_backup_key</string>
  <key>CartoucheUpdateSignatures</key>
  <string>$update_signatures</string>
</dict>
</plist>
PLIST
# What macOS says when the bridge first listens on the network, or the
# console first reaches the player's NAS or server, and when the console
# first adds the pictures of a game's album to Photos (CartoucheAlbumView):
# the words of Resources/InfoPlist.xcstrings, in English in the Info.plist
# and in each language's InfoPlist.strings for a Mac in French, Spanish or
# German (info_plist.py).
python3 "$here/info_plist.py" "$here/Resources/InfoPlist.xcstrings" "$app" >/dev/null
plutil -lint "$app/Contents/Info.plist" >/dev/null

# Ad hoc: macOS asks once, on the first start, to open it anyway
# (docs/getting-started.md). Its updates, downloaded by the app itself, are
# not quarantined and open without asking (Updater.swift).
codesign --force --deep --sign - "$app"
codesign --verify --deep --strict "$app"
echo "$app ($version)"
