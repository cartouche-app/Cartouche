#!/usr/bin/env bash
# For the experiment only: Cartouche, as app/scripts/build.sh prepares it, for
# the simulator, without the built-in SideStore, with CartoucheEssai in it,
# and the test game it starts. Writes build/sim/LiveContainer.app and
# build/sim/Guest.app.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HERE="$ROOT/vision-experiment"
cd "$ROOT"
app/scripts/prepare.sh
LC="$ROOT/build/app/work/src/LiveContainer"
cp "$HERE/CartoucheEssai.swift" "$HERE/CartoucheEssaiStart.m" "$LC/LiveContainerSwiftUI/Cartouche/"
python3 - "$LC" <<'PY'
import pathlib, sys
lc = pathlib.Path(sys.argv[1])

def edit(path, old, new):
    file = lc / path
    text = file.read_text()
    if text.count(old) != 1:
        sys.exit(f"{path}: {text.count(old)} times {old!r}")
    file.write_text(text.replace(old, new))

# The way the player would reopen Cartouche themselves: it leaves, and the
# script opens it again.
edit("LiveContainer/LCSharedUtils.m", "    int tries = 2;\n",
     '''    NSString *cartoucheEssai = [lcUserDefaults stringForKey:@"CartoucheEssaiReopen"];
    NSLog(@"[essai] reopens: %@", cartoucheEssai);
    if ([cartoucheEssai isEqualToString:@"byhand"]) {
        [NSUserDefaults.standardUserDefaults synchronize];
        exit(0);
    }
    int tries = [lcUserDefaults stringForKey:@"CartoucheEssaiOpens"].intValue ?: 2;
    NSLog(@"[essai] opens itself %d times", tries);
''')
# The window fix, or none.
edit("LiveContainer/Tweaks/Cartouche/CartoucheVisionWindow.m", "    if (!CartoucheVisionWindowReopened()) return;\n",
     '''    BOOL reopened = CartoucheVisionWindowReopened();
    NSString *part = [NSUserDefaults.lcUserDefaults stringForKey:@"CartoucheEssaiWindow"] ?: @"none";
    NSLog(@"[essai] window fix: %@, Cartouche opened itself: %d", part, reopened);
    if (!reopened || [part isEqualToString:@"none"]) return;
''')
# Behind the console too, which Cartouche no longer tries there.
edit("LiveContainerSwiftUI/Cartouche/CartoucheRunningGame.swift", "guard #available(iOS 18.0, *), !CartoucheDevice.isOnVisionPro,\n",
     "guard #available(iOS 18.0, *),\n")
# Where LiveProcess is, and what Cartouche hears of it, in the system's log.
process = "LiveProcess/main.m"
edit(process, '''    xpc_object_t properties = launch_copy_extension_properties_for_pid(getpid());
''', '''    NSLog(@"[essai] LiveProcess: NSExtensionMain");
    xpc_object_t properties = launch_copy_extension_properties_for_pid(getpid());
    NSLog(@"[essai] LiveProcess: properties %@", properties);
''')
edit(process, '''    // hook dlopen UIKit
''', '''    NSLog(@"[essai] LiveProcess: no plug-in service, goes on");
    // hook dlopen UIKit
''')
edit(process, '''    int (*orig_NSExtensionMain)(int argc, char * argv[]) = dlsym(RTLD_NEXT, "NSExtensionMain");
''', '''    NSLog(@"[essai] LiveProcess: the real NSExtensionMain");
    int (*orig_NSExtensionMain)(int argc, char * argv[]) = dlsym(RTLD_NEXT, "NSExtensionMain");
''')
edit(process, '''    // Let NSExtensionContext initialize, once it's done it will call CFRunLoopStop
''', '''    NSLog(@"[essai] LiveProcess: waits for its request");
    // Let NSExtensionContext initialize, once it's done it will call CFRunLoopStop
''')
edit(process, '''    extensionContext = context;
''', '''    NSLog(@"[essai] LiveProcess: its request comes");
    extensionContext = context;
''')
edit(process, '''    // Ensure app info is delivered
''', '''    NSLog(@"[essai] LiveProcess: goes on with its request");
    // Ensure app info is delivered
''')
edit(process, '''    return LiveContainerMain(argc, argv);
''', '''    NSLog(@"[essai] LiveProcess: LiveContainerMain");
    return LiveContainerMain(argc, argv);
''')
host = "LiveContainerSwiftUI/MultitaskSupport/AppSceneViewController.m"
edit(host, '''    [_extension beginExtensionRequestWithInputItems:@[item] completion:^(NSUUID *identifier) {
''', '''    NSLog(@"[essai] host: asks for LiveProcess, %@", _extension);
    [_extension beginExtensionRequestWithInputItems:@[item] completion:^(NSUUID *identifier) {
        NSLog(@"[essai] host: LiveProcess answers, %@", identifier);
''')
edit(host, '''        weakSelf.exitError = error;
''', '''        NSLog(@"[essai] host: LiveProcess gives up, %@", error);
        weakSelf.exitError = error;
''')
edit(host, '''    // At this point, the process is spawned and we're ready to create a scene to render in our app
''', '''    NSLog(@"[essai] host: sets up the scene of %d", self.pid);
    // At this point, the process is spawned and we're ready to create a scene to render in our app
''')
edit(host, '''        [self.delegate appSceneVCWillActivateScene:self];
''', '''        NSLog(@"[essai] host: the scene %@ is ready", self.sceneID);
        [self.delegate appSceneVCWillActivateScene:self];
''')
PY

URL="$(sed -n 's/^OPENSSL_URL="\(.*\)"$/\1/p' app/scripts/build.sh)"
SUM="$(sed -n 's/^OPENSSL_SHA256="\(.*\)"$/\1/p' app/scripts/build.sh)"
mkdir -p build/openssl "$LC/Dependencies"
curl -fsSL --retry 3 -o build/openssl/OpenSSL.zip "$URL"
echo "$SUM  build/openssl/OpenSSL.zip" | shasum -a 256 -c -
unzip -q build/openssl/OpenSSL.zip -d build/openssl
mv build/openssl/OpenSSL.xcframework "$LC/Dependencies/OpenSSL.xcframework"

# shellcheck source=/dev/null
source app/config.env
# Every error at once.
defaults write com.apple.dt.Xcode IDEBuildingContinueBuildingAfterErrors -bool YES
STARTED=$SECONDS
set +e
(
  cd "$LC"
  xcodebuild build \
    -project LiveContainer.xcodeproj -scheme LiveContainer \
    -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
    -configuration Release -derivedDataPath "$ROOT/build/dd" \
    -onlyUsePackageVersionsFromResolvedFile \
    ONLY_ACTIVE_ARCH=NO ARCHS=arm64 \
    SWIFT_OPTIMIZATION_LEVEL=-Onone SWIFT_COMPILATION_MODE=singlefile COMPILER_INDEX_STORE_ENABLE=NO \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM= DEVELOPMENT_TEAM_SUFFIX= \
    LIVECONTAINER_BUNDLE_IDENTIFIER="$CARTOUCHE_BUNDLE_ID"
) > "$ROOT/build/out/build.log" 2>&1
STATUS=$?
set -e
echo "xcodebuild: $STATUS after $((SECONDS - STARTED)) s"
if [ $STATUS -ne 0 ]; then
  grep -nE "error:|fatal error|Undefined symbol|ld: " "$ROOT/build/out/build.log" | head -60
  tail -30 "$ROOT/build/out/build.log"
  exit 1
fi

mkdir -p build/sim
cp -R build/dd/Build/Products/Release-iphonesimulator/LiveContainer.app build/sim/
APP="$ROOT/build/sim/LiveContainer.app"
mkdir -p "$APP/CartoucheCatalog/games"
cp catalog/devices.json catalog/nxnative.json catalog/covers.json "$APP/CartoucheCatalog/"
cp catalog/games/*.json "$APP/CartoucheCatalog/games/"
PB=/usr/libexec/PlistBuddy
$PB -c "Add :CartoucheBundleIdentifier string $CARTOUCHE_BUNDLE_ID" "$APP/Info.plist"
$PB -c "Add :CartoucheSourceURL string https://source.essai.invalid/source.json" "$APP/Info.plist"
$PB -c "Add :CartoucheCoversURL string https://covers.essai.invalid/covers.json" "$APP/Info.plist"
# As the trial's copy on the headset: its player's own certificate, no app
# group, LiveProcess kept.
$PB -c "Add :CartoucheImportedSigning bool true" "$APP/Info.plist"
rm -rf "$APP/PlugIns/ShareExtension.appex" "$APP/PlugIns/LaunchAppExtension.appex" "$APP/Settings.bundle"
find "$APP" -maxdepth 2 | sort | head -60

GUEST="$ROOT/build/sim/Guest.app"
mkdir -p "$GUEST"
cp "$HERE/guest-Info.plist" "$GUEST/Info.plist"
xcrun -sdk iphonesimulator clang -target arm64-apple-ios26.0-simulator -fobjc-arc -O1 -DGUEST \
  -framework UIKit -framework Metal -framework QuartzCore -framework AVFAudio -framework Foundation \
  -Wl,-headerpad,0x1000 -o "$GUEST/Guest" "$HERE/main.m"
codesign -s - --force "$GUEST"
for binary in "$APP/LiveContainer" "$APP/PlugIns/LiveProcess.appex/LiveProcess"; do
  codesign -dv "$binary" 2>&1 | head -4
done
