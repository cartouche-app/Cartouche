//
//  CartoucheVisionWindow.m
//  Cartouche
//
//  On an Apple Vision Pro, where Cartouche runs as an iPad app, keeps the
//  window of an app started in Cartouche's place on show. To start one,
//  Cartouche opens itself again and ends (LCSharedUtils.m), and the system
//  starts it anew, as the app. visionOS takes that opening while Cartouche
//  is still ending: it starts the new process as one nobody asked to see,
//  and puts its window in the background with its first picture, half a
//  second after it showed. The game goes on without a window: its sound is
//  heard, and nothing is seen (Cartouche#555). Here, where visionOS has the
//  window in the background in the app's first seconds, the app asks for it,
//  and visionOS shows it. Later on, the player closed it.
//
//  Only on an Apple Vision Pro, as NSProcessInfo's isiOSAppOnVision tells
//  from iOS 26.1 on, and only in Cartouche's place: behind the console,
//  where the game runs in LiveProcess, Cartouche shows its picture itself.
//  On an iPhone or an iPad, nothing changes.
//
//  app/scripts/prepare.sh copies this folder into LiveContainer's Tweaks
//  folder, which builds into LiveContainerShared, loaded before UIKit and
//  before the game: like CartoucheVisionControllers.m, this file finds
//  UIKit's names at run time, and starts once the app has finished
//  launching, before the system gives it its first scene. What it says goes
//  to the game's log, where nxnative keeps what is said in its process.
//

@import Foundation;
#include <dlfcn.h>
#include "../../utils.h"

/// How long the app keeps its window on show, from the moment the system
/// gives it, in seconds.
static const NSTimeInterval CartoucheVisionWindowWatch = 10;
/// How long it leaves visionOS to show the window before it looks again, in
/// seconds.
static const NSTimeInterval CartoucheVisionWindowPatience = 2;
/// How many times it asks for it, at most.
static const NSUInteger CartoucheVisionWindowAsks = 4;
/// UISceneActivationStateBackground.
static const NSInteger CartoucheVisionWindowBackground = 2;

// UIKit's and Launch Services', found at run time.
@protocol CartoucheVisionWindowUIKit
+ (id)sharedApplication;                                 // UIApplication
- (void)requestSceneSessionActivation:(id)session userActivity:(id)activity options:(id)options
                         errorHandler:(void (^)(NSError *error))handler;
- (id)session;                                           // UIScene
- (NSInteger)activationState;
+ (id)defaultWorkspace;                                  // LSApplicationWorkspace
- (void)openApplicationWithBundleIdentifier:(NSString *)identifier configuration:(id)configuration
                          completionHandler:(void (^)(BOOL success, NSError *error))handler;
@end

static id launchObserver;
/// The app's window, as UIKit's scene: the first the system gives it.
static __weak id window;
/// When the system gave it, and when the app last asked for it, as the
/// system's uptime.
static NSTimeInterval given, asked;
static NSUInteger asks;

/// One of UIKit's names, as it holds it.
static NSString *CartoucheVisionWindowName(const char *symbol) {
    NSString *__unsafe_unretained *name = (NSString *__unsafe_unretained *)dlsym(RTLD_DEFAULT, symbol);
    return name ? *name : nil;
}

/// Whether Cartouche runs on an Apple Vision Pro, as an iPad app.
static BOOL CartoucheVisionWindowOnHeadset(void) {
    if (@available(iOS 26.1, *)) {
        return [NSProcessInfo.processInfo isiOSAppOnVision];
    }
    return NO;
}

/// How long the app has had its window, in seconds.
static NSTimeInterval CartoucheVisionWindowAge(void) {
    return NSProcessInfo.processInfo.systemUptime - given;
}

/// Cartouche opens itself, which visionOS takes for a tap on its icon.
static void CartoucheVisionWindowOpen(void) {
    id workspace = [(Class<CartoucheVisionWindowUIKit>)NSClassFromString(@"LSApplicationWorkspace") defaultWorkspace];
    [(id<CartoucheVisionWindowUIKit>)workspace
        openApplicationWithBundleIdentifier:NSUserDefaults.lcMainBundle.bundleIdentifier
                              configuration:[NSClassFromString(@"_LSOpenConfiguration") new]
                          completionHandler:^(BOOL success, NSError *error) {
        NSLog(@"[Cartouche] the app's window: Cartouche opens itself, %@", success ? @"done" : error.localizedDescription);
    }];
}

/// Asks visionOS for the app's window where it has it in the background, and
/// looks again a little later. UIKit asks for it, but for an app whose
/// Info.plist allows one scene alone, as nxnative's games: Cartouche then
/// opens itself, as it does every other time.
static void CartoucheVisionWindowAsk(void) {
    id scene = window;
    if (!scene || [(id<CartoucheVisionWindowUIKit>)scene activationState] != CartoucheVisionWindowBackground) return;
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (asks == CartoucheVisionWindowAsks || CartoucheVisionWindowAge() > CartoucheVisionWindowWatch) return;
    if (asks && now - asked < CartoucheVisionWindowPatience / 2) return;
    asks += 1;
    asked = now;
    NSLog(@"[Cartouche] the app's window: visionOS has it in the background after %.1f s, the app asks for it",
          CartoucheVisionWindowAge());
    if (asks % 2) {
        id application = [(Class<CartoucheVisionWindowUIKit>)NSClassFromString(@"UIApplication") sharedApplication];
        [(id<CartoucheVisionWindowUIKit>)application
            requestSceneSessionActivation:[(id<CartoucheVisionWindowUIKit>)scene session]
                             userActivity:nil
                                  options:nil
                             errorHandler:^(NSError *error) {
            NSLog(@"[Cartouche] the app's window: UIKit does not ask for it, %@ %ld", error.domain, (long)error.code);
            CartoucheVisionWindowOpen();
        }];
    } else {
        CartoucheVisionWindowOpen();
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(CartoucheVisionWindowPatience * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ CartoucheVisionWindowAsk(); });
}

static void CartoucheVisionWindowStart(void) {
    // An app in Cartouche's place.
    if (!NSUserDefaults.lcGuestAppId || NSUserDefaults.isLiveProcess || NSUserDefaults.isSideStore) return;
    if (!CartoucheVisionWindowOnHeadset()) return;
    NSString *connects = CartoucheVisionWindowName("UISceneWillConnectNotification");
    NSString *shows = CartoucheVisionWindowName("UISceneDidActivateNotification");
    NSString *goes = CartoucheVisionWindowName("UISceneDidEnterBackgroundNotification");
    if (!connects || !shows || !goes) return;
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserverForName:connects object:nil queue:nil usingBlock:^(NSNotification *note) {
        if (given) return;
        given = NSProcessInfo.processInfo.systemUptime;
        window = note.object;
        // A window that never shows goes to no background either.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(CartoucheVisionWindowPatience * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ CartoucheVisionWindowAsk(); });
    }];
    [center addObserverForName:shows object:nil queue:nil usingBlock:^(NSNotification *note) {
        if (note.object != window || CartoucheVisionWindowAge() > 2 * CartoucheVisionWindowWatch) return;
        NSLog(@"[Cartouche] the app's window: it shows after %.1f s, asked for %lu times",
              CartoucheVisionWindowAge(), (unsigned long)asks);
    }];
    [center addObserverForName:goes object:nil queue:nil usingBlock:^(NSNotification *note) {
        if (note.object == window) CartoucheVisionWindowAsk();
    }];
}

__attribute__((constructor))
static void CartoucheVisionWindowInit(void) {
    // Without a queue, UIKit calls this as it says the app has finished
    // launching.
    launchObserver = [NSNotificationCenter.defaultCenter
        addObserverForName:@"UIApplicationDidFinishLaunchingNotification"
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *note) {
        [NSNotificationCenter.defaultCenter removeObserver:launchObserver];
        launchObserver = nil;
        CartoucheVisionWindowStart();
    }];
}
