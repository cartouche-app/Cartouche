//
//  CartoucheVisionWindow.m
//  Cartouche
//
//  On an Apple Vision Pro, where Cartouche runs as an iPad app, keeps on
//  show the window of a process Cartouche started by opening itself again:
//  an app in its place, a game first, or Cartouche as the player comes back
//  from one. LiveContainer goes from one to the other so
//  (LCSharedUtils.m, launchToGuestAppWithClassicMode:): it opens Cartouche
//  again, and ends the process it runs in. visionOS takes that opening while
//  the old process is still ending: it starts the new one as one nobody
//  asked to see, and puts its window in the background half a second after
//  it showed. A game goes on without a window: its sound is heard, and
//  nothing is seen (Cartouche#555). Here, where visionOS has the window in
//  the background in the process's first seconds, the process asks for it,
//  and visionOS shows it. Later on, or once it is back, the player closed
//  it, and it stays closed.
//
//  Only on an Apple Vision Pro, as NSProcessInfo's isiOSAppOnVision tells
//  from iOS 26.1 on, never behind the console, where Cartouche shows the
//  game's picture itself, and never where the player or visionOS opened
//  Cartouche. On an iPhone or an iPad, nothing changes.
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

/// How long the process keeps its window on show, from the moment the system
/// gives it, in seconds.
static const NSTimeInterval CartoucheVisionWindowWatch = 10;
/// How long it leaves visionOS to show the window before it looks again, and
/// how long the window it asked for stays before it is back for good, in
/// seconds.
static const NSTimeInterval CartoucheVisionWindowPatience = 2;
/// How many times it asks for it, at most.
static const NSUInteger CartoucheVisionWindowAsks = 4;
/// How long after Cartouche opened itself a process still starts for that,
/// in seconds.
static const NSTimeInterval CartoucheVisionWindowReopening = 60;
/// UISceneActivationStateBackground.
static const NSInteger CartoucheVisionWindowBackground = 2;

// UIKit's and Launch Services', found at run time.
@protocol CartoucheVisionWindowUIKit
+ (id)sharedApplication;                                 // UIApplication
- (BOOL)supportsMultipleScenes;
- (void)requestSceneSessionActivation:(id)session userActivity:(id)activity options:(id)options
                         errorHandler:(void (^)(NSError *error))handler;
- (id)session;                                           // UIScene
- (NSInteger)activationState;
+ (id)defaultWorkspace;                                  // LSApplicationWorkspace
- (void)openApplicationWithBundleIdentifier:(NSString *)identifier configuration:(id)configuration
                          completionHandler:(void (^)(BOOL success, NSError *error))handler;
@end

static id launchObserver;
/// The process's window, as UIKit's scene: the first the system gives it.
static __weak id window;
/// When the system gave it, when it last showed, and when the process last
/// asked for it, as the system's uptime.
static NSTimeInterval given, shown, asked;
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

/// Whether Cartouche opened itself to start this process: LCSharedUtils.m
/// leaves in Cartouche's defaults when it did, for one start.
static BOOL CartoucheVisionWindowReopened(void) {
    NSUserDefaults *defaults = NSUserDefaults.lcUserDefaults;
    NSTimeInterval since = NSDate.date.timeIntervalSince1970 - [defaults doubleForKey:@"cartoucheReopened"];
    [defaults removeObjectForKey:@"cartoucheReopened"];
    return since >= 0 && since < CartoucheVisionWindowReopening;
}

/// Where visionOS has SCENE, for the log, by its UISceneActivationState.
static NSString *CartoucheVisionWindowState(id scene) {
    if (!scene) return @"gone";
    NSInteger state = [(id<CartoucheVisionWindowUIKit>)scene activationState];
    if (state == CartoucheVisionWindowBackground) return @"in the background";
    return state == 0 ? @"on show" : state == 1 ? @"on show, inactive" : @"not on show yet";
}

/// How long after the system gave the window TIME came, in seconds.
static NSTimeInterval CartoucheVisionWindowAge(NSTimeInterval time) {
    return time - given;
}

// MARK: The two ways to ask for it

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

static BOOL CartoucheVisionWindowSeveral(id application, SEL _cmd) {
    return YES;
}

/// UIKit asks for SCENE. It refuses to for an app whose Info.plist allows
/// one scene alone, as nxnative's games' do, where visionOS goes by
/// Cartouche's, which allows several: so does UIKit, for this call. Where it
/// refuses all the same, Cartouche opens itself.
static void CartoucheVisionWindowRequest(id scene) {
    id application = [(Class<CartoucheVisionWindowUIKit>)NSClassFromString(@"UIApplication") sharedApplication];
    Method several = class_getInstanceMethod([application class], @selector(supportsMultipleScenes));
    IMP before = several ? method_setImplementation(several, (IMP)CartoucheVisionWindowSeveral) : NULL;
    [(id<CartoucheVisionWindowUIKit>)application
        requestSceneSessionActivation:[(id<CartoucheVisionWindowUIKit>)scene session]
                         userActivity:nil
                              options:nil
                         errorHandler:^(NSError *error) {
        NSLog(@"[Cartouche] the app's window: UIKit does not ask for it, %@ %ld", error.domain, (long)error.code);
        CartoucheVisionWindowOpen();
    }];
    if (before) method_setImplementation(several, before);
}

/// Asks visionOS for the window where it has it in the background, one way,
/// then the other, and looks again a little later.
static void CartoucheVisionWindowAsk(void) {
    id scene = window;
    if (!scene || [(id<CartoucheVisionWindowUIKit>)scene activationState] != CartoucheVisionWindowBackground) return;
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    // It just asked: visionOS may be on it.
    if (asks && now - asked < CartoucheVisionWindowPatience / 2) return;
    // The player closed it: later on, or once it was back and stayed.
    BOOL closed = CartoucheVisionWindowAge(now) > CartoucheVisionWindowWatch
        || (asks && shown > asked && now - shown > CartoucheVisionWindowPatience);
    if (closed || asks == CartoucheVisionWindowAsks) return;
    asks += 1;
    asked = now;
    NSLog(@"[Cartouche] the app's window: visionOS has it in the background after %.1f s, the app asks for it",
          CartoucheVisionWindowAge(now));
    if (asks % 2) {
        CartoucheVisionWindowRequest(scene);
    } else {
        CartoucheVisionWindowOpen();
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(CartoucheVisionWindowPatience * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ CartoucheVisionWindowAsk(); });
}

// MARK: The window

/// Takes SCENE, the first the system gives the process, for its window.
static void CartoucheVisionWindowTake(id scene) {
    if (given) return;
    given = NSProcessInfo.processInfo.systemUptime;
    window = scene;
    // A window that never shows goes to no background either.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(CartoucheVisionWindowPatience * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ CartoucheVisionWindowAsk(); });
    // Where it stands in the end, for whoever reads the game's log.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(CartoucheVisionWindowWatch * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        NSLog(@"[Cartouche] the app's window: %@ after %.0f s, asked for %lu times",
              CartoucheVisionWindowState(window), CartoucheVisionWindowWatch, (unsigned long)asks);
    });
}

static void CartoucheVisionWindowStart(void) {
    if (NSUserDefaults.isLiveProcess) return;
    if (!CartoucheVisionWindowOnHeadset()) return;
    if (!CartoucheVisionWindowReopened()) return;
    NSString *connects = CartoucheVisionWindowName("UISceneWillConnectNotification");
    NSString *shows = CartoucheVisionWindowName("UISceneDidActivateNotification");
    NSString *goes = CartoucheVisionWindowName("UISceneDidEnterBackgroundNotification");
    if (!connects || !shows || !goes) return;
    NSLog(@"[Cartouche] the app's window: Cartouche opened itself to start this app, and keeps its window on show");
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserverForName:connects object:nil queue:nil usingBlock:^(NSNotification *note) {
        CartoucheVisionWindowTake(note.object);
    }];
    [center addObserverForName:shows object:nil queue:nil usingBlock:^(NSNotification *note) {
        CartoucheVisionWindowTake(note.object);
        if (note.object != window) return;
        shown = NSProcessInfo.processInfo.systemUptime;
        if (CartoucheVisionWindowAge(shown) > 2 * CartoucheVisionWindowWatch) return;
        NSLog(@"[Cartouche] the app's window: it shows after %.1f s, asked for %lu times",
              CartoucheVisionWindowAge(shown), (unsigned long)asks);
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
