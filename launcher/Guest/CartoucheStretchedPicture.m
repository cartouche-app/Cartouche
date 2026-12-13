//
//  CartoucheStretchedPicture.m
//  Cartouche
//
//  In the process of one of nxnative's games, whether the player stretches
//  its picture to fill the screen in landscape (Stretch the picture, in the
//  game's settings): as Play starts the game, Cartouche writes the player's
//  choice in the game's data folder
//  (launcher/Sources/CartoucheStretchedPicture.swift); while it says so,
//  the picture fills the screen in landscape, stretched, and a finger on
//  the game follows it (CartoucheStretchedPictureView.m). Behind the
//  console, in LiveProcess, and in Cartouche's place alike. Only in
//  nxnative's games, never in Cartouche's own screens, in the built-in
//  SideStore or in another app.
//
//  app/scripts/prepare.sh copies this folder into LiveContainer's Tweaks
//  folder, which builds into LiveContainerShared, loaded before UIKit and
//  before the game: like CartoucheOtherAudio.m, this file names UIKit's
//  notification by its string, and nxnative's gamepad class by its name. It
//  starts once the game has finished launching, as UIKit says so, when the
//  game's classes are there and LiveContainer has set HOME to the game's
//  data folder, and before the game's first scene, where nxnative lays out
//  its views (front_ios.m, DmRootVC).
//

@import Foundation;
#include "../../utils.h"
#import "CartoucheStretchedPictureView.h"

static id launchObserver;

/// Whether this process runs one of nxnative's games: nxnative puts its dm
/// folder in each, and DMLanguage in their Info.plist
/// (CartouchePlayTimeCounter.m).
static BOOL CartoucheStretchedPictureIsGame(void) {
    if (!NSUserDefaults.lcGuestAppId || NSUserDefaults.isSideStore) return NO;
    NSBundle *game = NSBundle.mainBundle;
    return [NSFileManager.defaultManager fileExistsAtPath:[game.bundlePath stringByAppendingPathComponent:@"dm"]]
        || game.infoDictionary[@"DMLanguage"] != nil;
}

static void CartoucheStretchedPictureStart(void) {
    const char *home = getenv("HOME");
    if (!home || !CartoucheStretchedPictureIsGame() || !CartoucheStretchedPictureIsOn(@(home))) return;
    // nxnative's gamepad view, which its front end gives the layout of the
    // picture and the controls (DmGamepad.m).
    if (CartoucheStretchedPictureStretch(NSClassFromString(@"DmGamepad"))) {
        NSLog(@"[Cartouche] the picture fills the screen in landscape, stretched, as the player chose: a finger on the game follows it");
    } else {
        NSLog(@"[Cartouche] this game's nxnative lays out its picture in a way Cartouche does not know: the picture keeps its shape, as without the setting");
    }
}

__attribute__((constructor))
static void CartoucheStretchedPictureInit(void) {
    // Without a queue, UIKit calls this as it says the game has finished
    // launching, before it gives the game its first scene.
    launchObserver = [NSNotificationCenter.defaultCenter
        addObserverForName:@"UIApplicationDidFinishLaunchingNotification"
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *note) {
        [NSNotificationCenter.defaultCenter removeObserver:launchObserver];
        launchObserver = nil;
        CartoucheStretchedPictureStart();
    }];
}
