//
//  CartoucheVisionControllers.m
//  Cartouche
//
//  On an Apple Vision Pro, where Cartouche runs as an iPad app, brings a
//  controller's buttons and sticks to one of nxnative's games, in
//  Cartouche's place and behind the console alike. visionOS turns a
//  controller's presses into pinches and moves for the view the player
//  looks at, and the game hears nothing of them, unless a view says that it
//  takes them through GameController itself: a GCEventInteraction whose
//  handledEventTypes holds the gamepad's, from iOS 18 and visionOS 2 on, at
//  the root of the views that do. A game nxnative builds for the iPhone has
//  none, and on a headset its Circle, Select and Start buttons and its
//  sticks never reached it (Cartouche#555). Here, each window of the game
//  gets one as it shows, as SDL gives each window of its scene on visionOS.
//
//  Only on an Apple Vision Pro, as NSProcessInfo's isiOSAppOnVision tells
//  from iOS 26.1 on, and only in nxnative's games: never in Cartouche's own
//  screens, in the built-in SideStore or in another app. On an iPhone or an
//  iPad, nothing changes.
//
//  app/scripts/prepare.sh copies this folder into LiveContainer's Tweaks
//  folder, which builds into LiveContainerShared, loaded before UIKit and
//  before the game: like CartoucheControllerPause.m, this file finds UIKit's
//  and GameController's names at run time, which the game, nxnative's,
//  links. It starts once the game has finished launching, as UIKit says so.
//

@import Foundation;
#include <dlfcn.h>
#include "../../utils.h"

/// GameController's GCUIEventTypeGamepad, which GCEventInteraction.h
/// declares and test_vision_controllers.py reads with the iPhone's SDK on
/// the CI's Macs.
static const NSUInteger CartoucheVisionGamepadEvents = 1 << 0;

// UIKit's and GameController's, found at run time.
@protocol CartoucheVisionUIKit
+ (id)sharedApplication;                                 // UIApplication
- (NSSet *)connectedScenes;
- (NSArray *)windows;                                    // UIWindowScene
- (NSArray *)interactions;                               // UIView
- (void)addInteraction:(id)interaction;
- (NSUInteger)handledEventTypes;                         // GCEventInteraction
- (void)setHandledEventTypes:(NSUInteger)types;
@end

static id launchObserver;
static Class interactionClass;

/// One of UIKit's names, as it holds it.
static NSString *CartoucheVisionName(const char *symbol) {
    NSString *__unsafe_unretained *name = (NSString *__unsafe_unretained *)dlsym(RTLD_DEFAULT, symbol);
    return name ? *name : nil;
}

/// Whether this process runs one of nxnative's games: nxnative puts its dm
/// folder in each, and DMLanguage in their Info.plist
/// (CartouchePlayTimeCounter.m).
static BOOL CartoucheVisionIsGame(void) {
    NSBundle *game = NSBundle.mainBundle;
    return [NSFileManager.defaultManager fileExistsAtPath:[game.bundlePath stringByAppendingPathComponent:@"dm"]]
        || game.infoDictionary[@"DMLanguage"] != nil;
}

/// Whether Cartouche runs on an Apple Vision Pro, as an iPad app.
static BOOL CartoucheVisionIsHeadset(void) {
    if (@available(iOS 26.1, *)) {
        return [NSProcessInfo.processInfo isiOSAppOnVision];
    }
    return NO;
}

/// Gives WINDOW a GCEventInteraction for the gamepad's events, once.
static void CartoucheVisionTakeGamepad(id window) {
    if (![window respondsToSelector:@selector(addInteraction:)]) return;
    for (id interaction in [(id<CartoucheVisionUIKit>)window interactions]) {
        if ([interaction isKindOfClass:interactionClass]
            && ([(id<CartoucheVisionUIKit>)interaction handledEventTypes] & CartoucheVisionGamepadEvents)) return;
    }
    id interaction = [interactionClass new];
    [(id<CartoucheVisionUIKit>)interaction setHandledEventTypes:CartoucheVisionGamepadEvents];
    [(id<CartoucheVisionUIKit>)window addInteraction:interaction];
}

static void CartoucheVisionControllersStart(void) {
    // One of nxnative's games, in Cartouche's place or behind the console.
    if (!NSUserDefaults.lcGuestAppId || NSUserDefaults.isSideStore) return;
    if (!CartoucheVisionIsHeadset() || !CartoucheVisionIsGame()) return;
    interactionClass = NSClassFromString(@"GCEventInteraction");
    NSString *windowShown = CartoucheVisionName("UIWindowDidBecomeVisibleNotification");
    if (!interactionClass || ![interactionClass instancesRespondToSelector:@selector(setHandledEventTypes:)]
        || !windowShown) {
        NSLog(@"[Cartouche] on an Apple Vision Pro, this visionOS or this game has no GCEventInteraction: visionOS keeps the controller's presses it takes for itself");
        return;
    }
    [NSNotificationCenter.defaultCenter addObserverForName:windowShown object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(NSNotification *note) {
        CartoucheVisionTakeGamepad(note.object);
    }];
    // The windows the game shows already.
    id application = [(Class<CartoucheVisionUIKit>)NSClassFromString(@"UIApplication") sharedApplication];
    for (id scene in [(id<CartoucheVisionUIKit>)application connectedScenes]) {
        if (![scene respondsToSelector:@selector(windows)]) continue;
        for (id window in [(id<CartoucheVisionUIKit>)scene windows]) {
            CartoucheVisionTakeGamepad(window);
        }
    }
    NSLog(@"[Cartouche] on an Apple Vision Pro, each window of the game takes the controller's presses through GameController (GCEventInteraction)");
}

__attribute__((constructor))
static void CartoucheVisionControllersInit(void) {
    // Without a queue, UIKit calls this as it says the game has finished
    // launching.
    launchObserver = [NSNotificationCenter.defaultCenter
        addObserverForName:@"UIApplicationDidFinishLaunchingNotification"
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *note) {
        [NSNotificationCenter.defaultCenter removeObserver:launchObserver];
        launchObserver = nil;
        CartoucheVisionControllersStart();
    }];
}
