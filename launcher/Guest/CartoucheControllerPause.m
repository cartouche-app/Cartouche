//
//  CartoucheControllerPause.m
//  Cartouche
//
//  In one of nxnative's games started in Cartouche's place, the pause as
//  its last controller disconnects (CartoucheControllerPauseScreen.m,
//  docs/decisions/207.md): this follows the game's own scene, its
//  controllers, as GameController says they connect and go, and whether
//  the scene is in front, and tells it. Only in Cartouche's place: behind
//  the console, in LiveProcess, Cartouche's console pauses the game
//  (CartoucheControllerPause in CartoucheGamepad.swift); never in
//  Cartouche's own screens, in the built-in SideStore or in another app.
//
//  app/scripts/prepare.sh copies this folder into LiveContainer's Tweaks
//  folder, which builds into LiveContainerShared, loaded before UIKit and
//  before the game: like CartoucheUprightGame.m, this file finds UIKit's
//  and GameController's names at run time, which the game, nxnative's,
//  links. It starts once the game has finished launching, as UIKit says
//  so, when LiveContainer has set HOME to the game's data folder, and
//  before UIKit gives the game its first scene.
//

@import Foundation;
#include <dlfcn.h>
#include "../../utils.h"
#import "CartoucheControllerPauseScreen.h"

// UIKit's and GameController's, found at run time.
@protocol CartouchePauseStartUIKit
+ (id)sharedApplication;                                 // UIApplication
- (NSSet *)connectedScenes;
- (id)session;                                           // UIScene
- (id)delegate;
- (NSString *)role;                                      // UISceneSession
+ (NSArray *)controllers;                                // GCController
@end

static id launchObserver;
static NSString *dataFolder;
static NSString *gameRole;
/// The game's own scene, once it is followed.
static id followedScene;

/// One of UIKit's or GameController's names, as they hold it.
static NSString *CartouchePauseStartName(const char *symbol) {
    NSString *__unsafe_unretained *name = (NSString *__unsafe_unretained *)dlsym(RTLD_DEFAULT, symbol);
    return name ? *name : nil;
}

/// The controllers GameController has now; GONE, one that has just
/// disconnected, never among them.
static NSUInteger CartouchePauseStartControllers(id gone) {
    NSUInteger count = 0;
    for (id controller in [(Class<CartouchePauseStartUIKit>)NSClassFromString(@"GCController") controllers]) {
        if (controller != gone) count++;
    }
    return count;
}

/// Follows SCENE, if it is the game's own and none is yet: the first
/// scene of the application's role.
static void CartouchePauseStartFollow(id scene) {
    if (followedScene || ![[[(id<CartouchePauseStartUIKit>)scene session] role] isEqualToString:gameRole]) return;
    id delegate = [(id<CartouchePauseStartUIKit>)scene delegate];
    if (!delegate) return;
    followedScene = scene;
    if (CartoucheControllerPauseFollow(scene, delegate, dataFolder, CartouchePauseStartControllers(nil))) {
        NSLog(@"[Cartouche] in Cartouche's place, the game pauses 3 seconds after its last controller disconnects, Cartouche's screen over it");
    } else {
        NSLog(@"[Cartouche] in Cartouche's place, the game does not pause for its controller: the player turned it off, or this iOS has not the calls Cartouche's screen needs");
    }
}

/// Whether this process runs one of nxnative's games: nxnative puts its dm
/// folder in each, and DMLanguage in their Info.plist
/// (CartouchePlayTimeCounter.m).
static BOOL CartouchePauseStartIsGame(void) {
    NSBundle *game = NSBundle.mainBundle;
    return [NSFileManager.defaultManager fileExistsAtPath:[game.bundlePath stringByAppendingPathComponent:@"dm"]]
        || game.infoDictionary[@"DMLanguage"] != nil;
}

static void CartouchePauseStart(void) {
    // A game in Cartouche's place.
    if (!NSUserDefaults.lcGuestAppId || NSUserDefaults.isLiveProcess || NSUserDefaults.isSideStore) return;
    const char *home = getenv("HOME");
    if (!home || !CartouchePauseStartIsGame()) return;
    dataFolder = @(home);
    gameRole = CartouchePauseStartName("UIWindowSceneSessionRoleApplication");
    NSString *sceneCame = CartouchePauseStartName("UISceneWillConnectNotification");
    NSString *sceneActive = CartouchePauseStartName("UISceneDidActivateNotification");
    NSString *sceneResigning = CartouchePauseStartName("UISceneWillDeactivateNotification");
    NSString *controllerCame = CartouchePauseStartName("GCControllerDidConnectNotification");
    NSString *controllerWent = CartouchePauseStartName("GCControllerDidDisconnectNotification");
    if (!gameRole || !sceneCame || !sceneActive || !sceneResigning || !controllerCame || !controllerWent
        || !NSClassFromString(@"GCController")) {
        NSLog(@"[Cartouche] this iOS or this game has not the calls that pause a game in Cartouche's place for its controller: it plays on");
        return;
    }
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    NSOperationQueue *main = NSOperationQueue.mainQueue;
    [center addObserverForName:sceneCame object:nil queue:main usingBlock:^(NSNotification *note) {
        id scene = note.object;
        // Once UIKit has given the scene its delegate, nxnative's.
        dispatch_async(dispatch_get_main_queue(), ^{
            CartouchePauseStartFollow(scene);
        });
    }];
    [center addObserverForName:sceneActive object:nil queue:main usingBlock:^(NSNotification *note) {
        if (!followedScene) CartouchePauseStartFollow(note.object);
        if (note.object != followedScene) return;
        CartoucheControllerPauseInFront(YES);
        // What GameController says now: a controller may have gone while
        // the game was not in front.
        CartoucheControllerPauseControllersChanged(CartouchePauseStartControllers(nil));
    }];
    [center addObserverForName:sceneResigning object:nil queue:main usingBlock:^(NSNotification *note) {
        if (note.object == followedScene) CartoucheControllerPauseInFront(NO);
    }];
    [center addObserverForName:controllerCame object:nil queue:main usingBlock:^(NSNotification *note) {
        CartoucheControllerPauseControllersChanged(CartouchePauseStartControllers(nil));
    }];
    [center addObserverForName:controllerWent object:nil queue:main usingBlock:^(NSNotification *note) {
        CartoucheControllerPauseControllersChanged(CartouchePauseStartControllers(note.object));
    }];
    // A scene UIKit connected already.
    id application = [(Class<CartouchePauseStartUIKit>)NSClassFromString(@"UIApplication") sharedApplication];
    for (id scene in [(id<CartouchePauseStartUIKit>)application connectedScenes]) {
        CartouchePauseStartFollow(scene);
    }
}

__attribute__((constructor))
static void CartouchePauseInit(void) {
    // Without a queue, UIKit calls this as it says the game has finished
    // launching, before it gives the game its first scene.
    launchObserver = [NSNotificationCenter.defaultCenter
        addObserverForName:@"UIApplicationDidFinishLaunchingNotification"
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *note) {
        [NSNotificationCenter.defaultCenter removeObserver:launchObserver];
        launchObserver = nil;
        CartouchePauseStart();
    }];
}
