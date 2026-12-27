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
//  heard, and nothing is seen (Cartouche#555). Here, the app asks visionOS
//  for its own window again: as the window first shows, and each time
//  visionOS takes it away in the first seconds. Later on, the player did.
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
//  launching, before the system gives it its first scene.
//

@import Foundation;
#include <dlfcn.h>
#include "../../utils.h"

/// How long the app keeps its window on show after it first showed, in
/// seconds.
static const NSTimeInterval CartoucheVisionWindowWatch = 10;
/// How many times it asks for it in that time, at most.
static const NSUInteger CartoucheVisionWindowAsks = 4;

// UIKit's and Launch Services', found at run time.
@protocol CartoucheVisionWindowUIKit
+ (id)sharedApplication;                                 // UIApplication
- (void)requestSceneSessionActivation:(id)session userActivity:(id)activity options:(id)options
                         errorHandler:(void (^)(NSError *error))handler;
- (id)session;                                           // UIScene
+ (id)defaultWorkspace;                                  // LSApplicationWorkspace
- (void)openApplicationWithBundleIdentifier:(NSString *)identifier configuration:(id)configuration
                          completionHandler:(void (^)(BOOL success, NSError *error))handler;
@end

static id launchObserver;
/// When the app's window first showed, as the system's uptime; 0 before.
static NSTimeInterval firstShown;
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

/// Asks visionOS to show SCENE's window. UIKit refuses for an app whose
/// Info.plist allows one scene alone, as nxnative's games: Cartouche then
/// opens itself, which the system takes for a tap on its icon.
static void CartoucheVisionWindowAsk(id scene, NSString *when) {
    if (asks == CartoucheVisionWindowAsks) return;
    asks += 1;
    NSLog(@"[Cartouche] on an Apple Vision Pro, asks for the window of the app %@", when);
    id application = [(Class<CartoucheVisionWindowUIKit>)NSClassFromString(@"UIApplication") sharedApplication];
    [(id<CartoucheVisionWindowUIKit>)application requestSceneSessionActivation:[(id<CartoucheVisionWindowUIKit>)scene session]
                                                                  userActivity:nil options:nil
                                                                  errorHandler:^(NSError *error) {
        NSLog(@"[Cartouche] UIKit does not ask for the window (%@ %ld): Cartouche opens itself", error.domain, (long)error.code);
        id workspace = [(Class<CartoucheVisionWindowUIKit>)NSClassFromString(@"LSApplicationWorkspace") defaultWorkspace];
        [(id<CartoucheVisionWindowUIKit>)workspace
            openApplicationWithBundleIdentifier:NSUserDefaults.lcMainBundle.bundleIdentifier
                                  configuration:[NSClassFromString(@"_LSOpenConfiguration") new]
                              completionHandler:^(BOOL success, NSError *refusal) {
            NSLog(@"[Cartouche] Cartouche opened itself: %@", success ? @"yes" : refusal.localizedDescription);
        }];
    }];
}

static void CartoucheVisionWindowStart(void) {
    // An app in Cartouche's place.
    if (!NSUserDefaults.lcGuestAppId || NSUserDefaults.isLiveProcess || NSUserDefaults.isSideStore) return;
    if (!CartoucheVisionWindowOnHeadset()) return;
    NSString *shown = CartoucheVisionWindowName("UISceneDidActivateNotification");
    NSString *taken = CartoucheVisionWindowName("UISceneDidEnterBackgroundNotification");
    if (!shown || !taken) return;
    [NSNotificationCenter.defaultCenter addObserverForName:shown object:nil queue:nil usingBlock:^(NSNotification *note) {
        if (firstShown) return;
        firstShown = NSProcessInfo.processInfo.systemUptime;
        CartoucheVisionWindowAsk(note.object, @"as it first shows");
    }];
    [NSNotificationCenter.defaultCenter addObserverForName:taken object:nil queue:nil usingBlock:^(NSNotification *note) {
        if (!firstShown || NSProcessInfo.processInfo.systemUptime - firstShown > CartoucheVisionWindowWatch) return;
        CartoucheVisionWindowAsk(note.object, @"visionOS has put in the background");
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
