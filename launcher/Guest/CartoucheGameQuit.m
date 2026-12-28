//
//  CartoucheGameQuit.m
//  Cartouche
//
//  In the process of a game behind the console, what lets the game save
//  before the console ends it (docs/decisions/262.md): from the moment the
//  game has finished launching, the console can ask it whether it has
//  something to save (CartoucheGameQuitRequest.m,
//  launcher/Sources/CartoucheGameHost.swift). For one that has, the console
//  lets it run until it has saved. In every app Cartouche runs behind the
//  console, so that Cartouche never waits for an answer that cannot come;
//  not in the built-in SideStore, which nobody quits. In Cartouche's place,
//  the game's own Home button asks the same (CartoucheGameInPlace.m).
//
//  app/scripts/prepare.sh copies this folder into LiveContainer's Tweaks
//  folder, which builds into LiveContainerShared, loaded before UIKit and
//  before the game: like CartouchePlayTimeCounter.m, this file names
//  UIKit's notification by its string. It starts once the game has
//  finished launching, as UIKit says so, when LiveContainer has set HOME to
//  the game's data folder.
//

@import Foundation;
#include "../../utils.h"
#include "../Tweaks.h"
#import "CartoucheGameQuitRequest.h"

static id launchObserver;

__attribute__((constructor))
static void CartoucheGameQuitInit(void) {
    launchObserver = [NSNotificationCenter.defaultCenter
        addObserverForName:@"UIApplicationDidFinishLaunchingNotification"
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *note) {
        [NSNotificationCenter.defaultCenter removeObserver:launchObserver];
        launchObserver = nil;
        const char *home = getenv("HOME");
        if (!NSUserDefaults.isLiveProcess || !NSUserDefaults.lcGuestAppId || NSUserDefaults.isSideStore || !home) return;
        CartoucheGameQuitListen(@(home).lastPathComponent.UTF8String, ^{
            return (const void *)getGuestAppHeader();
        });
    }];
}
