//
//  CartoucheGameInPlace.m
//  Cartouche
//
//  In one of nxnative's games started in Cartouche's place, what Cartouche's
//  console does over a game behind it: the pause as the game's last
//  controller disconnects (CartoucheControllerPauseScreen.m,
//  docs/decisions/207.md), and the Home button, which pauses the game and
//  brings the player back to Cartouche (CartoucheInPlaceHome.m,
//  docs/decisions/247.md). This follows the game's own scene, whether it is
//  in front, and its controllers, as GameController says they connect and
//  go and what they press, tells both, and ends the game when the player
//  goes back to Cartouche, once it has saved if it is one of those that
//  save as they end (CartoucheGameQuitRequest.m, docs/decisions/262.md).
//  Only in Cartouche's place: behind the console, in LiveProcess,
//  Cartouche's console does all this; never in Cartouche's own screens, in
//  the built-in SideStore or in another app.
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
#include <unistd.h>
#include "../../LCSharedUtils.h"
#include "../../utils.h"
#include "../Tweaks.h"
#import "CartoucheControllerPauseScreen.h"
#import "CartoucheGameQuitRequest.h"
#import "CartoucheInPlaceHome.h"
#import "CartoucheInPlaceUIKit.h"

/// What a button of a controller calls: the button, its value, whether it
/// is pressed.
typedef void (^CartoucheGameInPlacePress)(id button, float value, BOOL pressed);

// UIKit's and GameController's, found at run time.
@protocol CartoucheGameInPlaceNames
+ (id)sharedApplication;                                 // UIApplication
- (NSSet *)connectedScenes;
- (id)delegate;                                          // UIApplication, UIScene
- (void)applicationWillTerminate:(id)application;        // UIApplicationDelegate
- (id)session;                                           // UIScene
- (NSString *)role;                                      // UISceneSession
+ (NSArray *)controllers;                                // GCController
- (id)extendedGamepad;
- (id)buttonA;                                           // GCExtendedGamepad
- (id)buttonB;
- (id)buttonHome;
- (id)leftThumbstickButton;
- (id)rightThumbstickButton;
- (id)leftThumbstick;
- (id)dpad;
- (id)up;                                                // GCControllerDirectionPad
- (id)down;
- (id)left;
- (id)right;
- (id)xAxis;
- (id)yAxis;
- (float)value;                                          // GCControllerAxisInput
- (BOOL)isPressed;                                       // GCControllerButtonInput
- (void)setPressedChangedHandler:(CartoucheGameInPlacePress)handler;
@end

static id launchObserver;
static NSString *dataFolder;
static NSString *gameRole;
/// The game's own scene, once it is followed.
static id followedScene;

// MARK: The controllers

/// The controllers GameController has now, but GONE, one that has just
/// disconnected.
static NSArray *CartoucheGameInPlaceControllers(id gone) {
    NSMutableArray *controllers = [NSMutableArray array];
    for (id controller in [(Class<CartoucheGameInPlaceNames>)NSClassFromString(@"GCController") controllers]) {
        if (controller != gone) [controllers addObject:controller];
    }
    return controllers;
}

/// CONTROLLER's Home button, whose presses nxnative asks iOS for
/// (DmGamepad.m, pad_listen), and both its sticks pressed in, held for a
/// second, do what the Home button on the screen does, as behind the
/// console (CartoucheHomeHold.swift). On these buttons alone, whose
/// handlers nxnative leaves alone, never on the whole gamepad, whose
/// handler is nxnative's.
static void CartoucheGameInPlaceWatch(id controller) {
    id pad = [(id<CartoucheGameInPlaceNames>)controller extendedGamepad];
    if (!pad) return;
    [(id<CartoucheGameInPlaceNames>)[(id<CartoucheGameInPlaceNames>)pad buttonHome]
        setPressedChangedHandler:^(id button, float value, BOOL pressed) {
        if (!pressed) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            CartoucheInPlaceHomeAsk(CartoucheInPlaceHomeWayController);
        });
    }];
    id<CartoucheGameInPlaceNames> left = [(id<CartoucheGameInPlaceNames>)pad leftThumbstickButton];
    id<CartoucheGameInPlaceNames> right = [(id<CartoucheGameInPlaceNames>)pad rightThumbstickButton];
    if (!left || !right) return;
    __weak id<CartoucheGameInPlaceNames> weakLeft = left;
    __weak id<CartoucheGameInPlaceNames> weakRight = right;
    __block BOOL held = NO;
    CartoucheGameInPlacePress changed = ^(id button, float value, BOOL pressed) {
        // The button that changed as its handler says; the other as it is.
        BOOL leftDown = button == weakLeft ? pressed : [weakLeft isPressed];
        BOOL rightDown = button == weakRight ? pressed : [weakRight isPressed];
        BOOL both = leftDown && rightDown;
        if (both == held) return;
        held = both;
        dispatch_async(dispatch_get_main_queue(), ^{
            CartoucheInPlaceHomeSticks(both);
        });
    };
    [left setPressedChangedHandler:changed];
    [right setPressedChangedHandler:changed];
    CartoucheInPlaceHomeHasSticks();
}

/// What the controllers press on the Home button's screen, all together.
typedef NS_OPTIONS(NSUInteger, CartoucheGameInPlacePressed) {
    CartoucheGameInPlacePressedPrevious = 1 << 0,
    CartoucheGameInPlacePressedNext = 1 << 1,
    /// A, as the console plays a game with it (CartoucheGamepad.swift).
    CartoucheGameInPlacePressedTake = 1 << 2,
    /// B, or the Home button again.
    CartoucheGameInPlacePressedBack = 1 << 3,
};

static dispatch_source_t readTimer;
/// What was pressed at the last reading, and what of it came down since
/// the screen showed: a button already down as it showed does nothing.
static CartoucheGameInPlacePressed lastPressed;
static CartoucheGameInPlacePressed cameDown;

static CartoucheGameInPlacePressed CartoucheGameInPlaceReadControllers(void) {
    CartoucheGameInPlacePressed pressed = 0;
    BOOL (^down)(id) = ^BOOL(id button) { return [(id<CartoucheGameInPlaceNames>)button isPressed]; };
    for (id controller in CartoucheGameInPlaceControllers(nil)) {
        id<CartoucheGameInPlaceNames> pad = [(id<CartoucheGameInPlaceNames>)controller extendedGamepad];
        if (!pad) continue;
        id<CartoucheGameInPlaceNames> dpad = [pad dpad];
        id<CartoucheGameInPlaceNames> stick = [pad leftThumbstick];
        // Past half its travel, as in the console.
        float x = [(id<CartoucheGameInPlaceNames>)[stick xAxis] value];
        float y = [(id<CartoucheGameInPlaceNames>)[stick yAxis] value];
        if (down([dpad left]) || down([dpad up]) || x < -0.5f || y > 0.5f) pressed |= CartoucheGameInPlacePressedPrevious;
        if (down([dpad right]) || down([dpad down]) || x > 0.5f || y < -0.5f) pressed |= CartoucheGameInPlacePressedNext;
        if (down([pad buttonA])) pressed |= CartoucheGameInPlacePressedTake;
        if (down([pad buttonB]) || down([pad buttonHome])) pressed |= CartoucheGameInPlacePressedBack;
    }
    return pressed;
}

/// Reads the controllers, which the paused game does not hear: a direction
/// as it comes down; A and B as they come up, so that the game that comes
/// back does not take the press for itself.
static void CartoucheGameInPlaceRead(void) {
    CartoucheGameInPlacePressed pressed = CartoucheGameInPlaceReadControllers();
    CartoucheGameInPlacePressed came = pressed & ~lastPressed;
    CartoucheGameInPlacePressed went = lastPressed & ~pressed & cameDown;
    lastPressed = pressed;
    cameDown = (cameDown | came) & pressed;
    if (came & CartoucheGameInPlacePressedPrevious) CartoucheInPlaceHomeMove(CartoucheInPlaceMovePrevious);
    if (came & CartoucheGameInPlacePressedNext) CartoucheInPlaceHomeMove(CartoucheInPlaceMoveNext);
    if (went & CartoucheGameInPlacePressedTake) {
        CartoucheInPlaceHomeMove(CartoucheInPlaceMoveTake);
    } else if (went & CartoucheGameInPlacePressedBack) {
        CartoucheInPlaceHomeResume();
    }
}

/// The controllers are read while the Home button's screen shows (PAUSED).
static void CartoucheGameInPlacePaused(BOOL paused) {
    if (readTimer) dispatch_source_cancel(readTimer);
    readTimer = nil;
    if (!paused) return;
    lastPressed = CartoucheGameInPlaceReadControllers();
    cameDown = 0;
    readTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(readTimer, DISPATCH_TIME_NOW, NSEC_PER_SEC / 30, NSEC_PER_SEC / 100);
    dispatch_source_set_event_handler(readTimer, ^{
        CartoucheGameInPlaceRead();
    });
    dispatch_resume(readTimer);
}

// MARK: The way back

/// Ends the game and opens Cartouche again, as LiveContainer opens itself
/// from an app that runs in its place: iOS opens Cartouche's app anew, with
/// no game to start, then this process ends.
static void CartoucheGameInPlaceLeave(void) {
    // First, the game hears that it ends, as iOS tells an app it ends:
    // nxnative writes so in its events (main.m, applicationWillTerminate),
    // which Cartouche reads as the player's quit, and the play time's last
    // seconds are kept (CartouchePlayTimeCounter.m).
    id application = [(Class<CartoucheGameInPlaceNames>)NSClassFromString(@"UIApplication") sharedApplication];
    id delegate = [(id<CartoucheGameInPlaceNames>)application delegate];
    if ([delegate respondsToSelector:@selector(applicationWillTerminate:)]) {
        [(id<CartoucheGameInPlaceNames>)delegate applicationWillTerminate:application];
    }
    NSString *ending = CartoucheUIKitName("UIApplicationWillTerminateNotification");
    if (ending) [NSNotificationCenter.defaultCenter postNotificationName:ending object:application];
    [NSUserDefaults.standardUserDefaults synchronize];
    [NSClassFromString(@"LCSharedUtils") launchToGuestAppWithClassicMode:0];
    // Should iOS not open it, the game ends all the same: the player opens
    // Cartouche.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        _exit(0);
    });
}

// MARK: The game's scene

/// Follows SCENE, if it is the game's own and none is yet: the first
/// scene of the application's role.
static void CartoucheGameInPlaceFollow(id scene) {
    if (followedScene || ![[[(id<CartoucheGameInPlaceNames>)scene session] role] isEqualToString:gameRole]) return;
    id delegate = [(id<CartoucheGameInPlaceNames>)scene delegate];
    if (!delegate) return;
    followedScene = scene;
    NSArray *controllers = CartoucheGameInPlaceControllers(nil);
    if (CartoucheControllerPauseFollow(scene, delegate, dataFolder, controllers.count)) {
        NSLog(@"[Cartouche] in Cartouche's place, the game pauses 3 seconds after its last controller disconnects, Cartouche's screen over it");
    } else {
        NSLog(@"[Cartouche] in Cartouche's place, the game does not pause for its controller: the player turned it off, or this iOS has not the calls Cartouche's screen needs");
    }
    if (CartoucheInPlaceHomeFollow(scene, delegate, dataFolder, ^(BOOL paused) {
        CartoucheGameInPlacePaused(paused);
    }, ^(void (^saves)(void), void (^ends)(void)) {
        CartoucheGameQuitAsk(getGuestAppHeader(), saves, ends);
    }, ^{
        CartoucheGameInPlaceLeave();
    })) {
        NSLog(@"[Cartouche] in Cartouche's place, the game has a Home button, which pauses it and goes back to Cartouche");
        for (id controller in controllers) CartoucheGameInPlaceWatch(controller);
    } else {
        NSLog(@"[Cartouche] in Cartouche's place, the game has no Home button: this iOS has not the calls it needs");
    }
}

/// Whether this process runs one of nxnative's games: nxnative puts its dm
/// folder in each, and DMLanguage in their Info.plist
/// (CartouchePlayTimeCounter.m).
static BOOL CartoucheGameInPlaceIsGame(void) {
    NSBundle *game = NSBundle.mainBundle;
    return [NSFileManager.defaultManager fileExistsAtPath:[game.bundlePath stringByAppendingPathComponent:@"dm"]]
        || game.infoDictionary[@"DMLanguage"] != nil;
}

static void CartoucheGameInPlaceStart(void) {
    // A game in Cartouche's place.
    if (!NSUserDefaults.lcGuestAppId || NSUserDefaults.isLiveProcess || NSUserDefaults.isSideStore) return;
    const char *home = getenv("HOME");
    if (!home || !CartoucheGameInPlaceIsGame()) return;
    dataFolder = @(home);
    gameRole = CartoucheUIKitName("UIWindowSceneSessionRoleApplication");
    NSString *sceneCame = CartoucheUIKitName("UISceneWillConnectNotification");
    NSString *sceneActive = CartoucheUIKitName("UISceneDidActivateNotification");
    NSString *sceneResigning = CartoucheUIKitName("UISceneWillDeactivateNotification");
    NSString *controllerCame = CartoucheUIKitName("GCControllerDidConnectNotification");
    NSString *controllerWent = CartoucheUIKitName("GCControllerDidDisconnectNotification");
    if (!gameRole || !sceneCame || !sceneActive || !sceneResigning || !controllerCame || !controllerWent
        || !NSClassFromString(@"GCController")) {
        NSLog(@"[Cartouche] this iOS or this game has not the calls that follow a game in Cartouche's place: no Home button, no pause for its controller");
        return;
    }
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    NSOperationQueue *main = NSOperationQueue.mainQueue;
    [center addObserverForName:sceneCame object:nil queue:main usingBlock:^(NSNotification *note) {
        id scene = note.object;
        // Once UIKit has given the scene its delegate, nxnative's, which
        // makes the game's window.
        dispatch_async(dispatch_get_main_queue(), ^{
            CartoucheGameInPlaceFollow(scene);
        });
    }];
    [center addObserverForName:sceneActive object:nil queue:main usingBlock:^(NSNotification *note) {
        if (!followedScene) CartoucheGameInPlaceFollow(note.object);
        if (note.object != followedScene) return;
        CartoucheControllerPauseInFront(YES);
        // What GameController says now: a controller may have gone while
        // the game was not in front.
        CartoucheControllerPauseControllersChanged(CartoucheGameInPlaceControllers(nil).count);
        CartoucheInPlaceHomeCameToFront();
    }];
    [center addObserverForName:sceneResigning object:nil queue:main usingBlock:^(NSNotification *note) {
        if (note.object != followedScene) return;
        CartoucheControllerPauseInFront(NO);
        CartoucheInPlaceHomeSticks(NO);
    }];
    [center addObserverForName:controllerCame object:nil queue:main usingBlock:^(NSNotification *note) {
        CartoucheControllerPauseControllersChanged(CartoucheGameInPlaceControllers(nil).count);
        CartoucheGameInPlaceWatch(note.object);
    }];
    [center addObserverForName:controllerWent object:nil queue:main usingBlock:^(NSNotification *note) {
        CartoucheControllerPauseControllersChanged(CartoucheGameInPlaceControllers(note.object).count);
        CartoucheInPlaceHomeSticks(NO);
    }];
    // A scene UIKit connected already.
    id application = [(Class<CartoucheGameInPlaceNames>)NSClassFromString(@"UIApplication") sharedApplication];
    for (id scene in [(id<CartoucheGameInPlaceNames>)application connectedScenes]) {
        CartoucheGameInPlaceFollow(scene);
    }
}

__attribute__((constructor))
static void CartoucheGameInPlaceInit(void) {
    // Without a queue, UIKit calls this as it says the game has finished
    // launching, before it gives the game its first scene.
    launchObserver = [NSNotificationCenter.defaultCenter
        addObserverForName:@"UIApplicationDidFinishLaunchingNotification"
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *note) {
        [NSNotificationCenter.defaultCenter removeObserver:launchObserver];
        launchObserver = nil;
        CartoucheGameInPlaceStart();
    }];
}
