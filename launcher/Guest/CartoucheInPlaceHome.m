//
//  CartoucheInPlaceHome.m
//  Cartouche
//
//  A game started in Cartouche's place had no way back to Cartouche but
//  the App Switcher: behind the console, a Home button over the game brings
//  the console back (CartoucheGameScreen.swift), and here, nothing of the
//  console runs while the game plays. This gives it one, from inside the
//  game (docs/decisions/247.md).
//
//  The button is the console's own: a house at the bottom of the screen, in
//  the middle, which fades away 3 seconds after the game shows, comes back
//  to the front or from a pause, and a touch on its place brings it back;
//  the first time ever, a line over it says so. It is a view of the game's
//  own window, over nxnative's: it takes the touches on it alone, and turns
//  with the game. VoiceOver and Switch Control keep it. A controller's Home
//  button, where iOS hands it to the game, and both sticks of a controller
//  held in for a second do the same, as over a game behind the console
//  (CartoucheHomeHold.swift).
//
//  It cannot do what the console's does, keep the game under the console:
//  the game is Cartouche's own process (docs/decisions.md, 38), and has to
//  end for Cartouche to open. So it pauses the game first, as a controller
//  that disconnects does (CartoucheInPlaceScreen.m), and its screen says
//  what going back costs: the game closes, and what is not saved is lost.
//  Resume, a controller's B or its Home button bring the game back; Back to
//  Cartouche ends it and opens Cartouche again. On the screen, a controller
//  goes from one to the other and takes one with A. A game that keeps
//  progress in memory until it ends saves it first, as it does when the
//  player quits it on the console (CartoucheGameQuitRequest.m,
//  docs/decisions/262.md): it runs again under the screen, which says so.
//
//  Each pause goes in a record in the game's data folder, with how the
//  player asked for it and how it ended, which Cartouche reads as it opens
//  again (launcher/Sources/CartoucheHomeInPlace.swift), and in the game's
//  log, nxnative's log.txt.
//
//  app/scripts/prepare.sh copies this folder into LiveContainer's Tweaks
//  folder, which builds into LiveContainerShared, loaded in every
//  LiveContainer process before UIKit: this file finds UIKit's classes and
//  names at run time (CartoucheInPlaceUIKit.h). CartoucheGameInPlace.m
//  starts it in a game in Cartouche's place, tells it what the controllers
//  do, and ends the game for it. It needs neither LiveContainer nor a game,
//  so that the launcher's harness runs it in a scene of its own
//  (launcher/Harness/Tests/InPlaceHomeTests.swift), and its gallery shows
//  the button and its screen.
//

@import Foundation;
#import "CartoucheControllerPauseScreen.h"
#import "CartoucheInPlaceHome.h"
#import "CartoucheInPlaceUIKit.h"

NSString *const CartoucheInPlaceHomeFile = @"Library/Cartouche/HomeInPlace.plist";
NSString *const CartoucheInPlaceHomeRecordFile = @"Library/Cartouche/HomesInPlace.plist";
const NSTimeInterval CartoucheInPlaceHomeStays = 3;
const NSTimeInterval CartoucheInPlaceHomeHoldDelay = 1;
const int CartoucheInPlaceHomeAnswer = 2;
int CartoucheInPlaceHomePatience = 16;
const int CartoucheInPlaceHomeOffersToLeave = 5;

/// How much of the button shows while it shows, and once it has faded
/// away: more than UIKit's 0.01, below which a view takes no touch
/// (CartoucheGameScreen.homeOpacity and fadedHomeOpacity).
static const double CartoucheInPlaceHomeOpacity = 0.75;
static const double CartoucheInPlaceHomeFadedOpacity = 0.02;

/// What the button's touches call.
@interface CartoucheInPlaceHomeTouches : NSObject
- (void)began:(id)button;
- (void)ended:(id)button;
- (void)left:(id)button;
@end

static BOOL following;
static void (^pausedChanged)(BOOL);
static void (^askGame)(void (^saves)(void), void (^ends)(void));
static void (^leaveGame)(void);
// The words Play wrote.
static NSString *gameName;
static NSString *buttonLabel;
static NSString *messageText;
static NSString *resumeText;
static NSString *leavingText;
static NSString *savingText;
/// Said once ever, as the button fades away, and once a start, with a
/// controller: nil once said.
static NSString *fadesText;
static NSString *sticksText;
static NSString *recordPath;
// The button.
static CartoucheInPlaceHomeTouches *touches;
static id homeButton;
static id shownHint;
static BOOL shows;
static uint64_t fadeGeneration;
/// The touch on the button that is under way began while it had faded away:
/// it only brings the button back.
static BOOL touchBringsItBack;
static NSArray *assistiveObservers;
// The pause.
static BOOL pausedByHome;
static BOOL leaving;
static id homeView;
static uint64_t holdGeneration;
/// The way back to Cartouche under way, until the game ends: what comes
/// after, for another, does nothing.
static uint64_t leaveGeneration;
/// A controller with two sticks to press in connected.
static BOOL hasSticks;

/// One of UIKit's questions of the iPhone's accessibility settings.
static BOOL CartoucheInPlaceHomeAsks(const char *symbol) {
    BOOL (*asks)(void) = (BOOL (*)(void))CartoucheUIKitSymbol(symbol);
    return asks && asks();
}

/// VoiceOver and Switch Control reach the buttons on screen only.
static BOOL CartoucheInPlaceHomeIsKept(void) {
    return CartoucheInPlaceHomeAsks("UIAccessibilityIsVoiceOverRunning")
        || CartoucheInPlaceHomeAsks("UIAccessibilityIsSwitchControlRunning");
}

static id CartoucheInPlaceHomeColor(double white, double alpha) {
    return [CartoucheUIKitClass(@"UIColor") colorWithWhite:white alpha:alpha];
}

// MARK: The button and its line

id CartoucheInPlaceHomeMakeButton(NSString *label) {
    Class<CartoucheUIKitClasses> imageClass = CartoucheUIKitClass(@"UIImage");
    Class<CartoucheUIKitClasses> symbolClass = CartoucheUIKitClass(@"UIImageSymbolConfiguration");
    Class<CartoucheUIKitClasses> configurationClass = CartoucheUIKitClass(@"UIButtonConfiguration");
    Class<CartoucheUIKitClasses> buttonClass = CartoucheUIKitClass(@"UIButton");
    if (!imageClass || !symbolClass || !configurationClass || !buttonClass || !NSClassFromString(@"UIColor")) return nil;
    // As CartoucheGameScreen makes the console's.
    id<CartoucheUIKit> configuration = [configurationClass plainButtonConfiguration];
    [configuration setImage:[imageClass systemImageNamed:@"house.fill"
                                       withConfiguration:[symbolClass configurationWithPointSize:13 weight:CartoucheUIKitSymbolBold]]];
    [configuration setBaseForegroundColor:CartoucheInPlaceHomeColor(1, 1)];
    id<CartoucheUIKit> background = [configuration background];
    [background setBackgroundColor:CartoucheInPlaceHomeColor(0, 0.4)];
    [background setStrokeColor:CartoucheInPlaceHomeColor(1, 0.3)];
    [background setStrokeWidth:1];
    [configuration setBackground:background];
    [configuration setCornerStyle:CartoucheUIKitCapsule];
    [configuration setContentInsets:(CartoucheUIKitInsets){.top = 6, .leading = 18, .bottom = 6, .trailing = 18}];
    id<CartoucheUIKit> button = [buttonClass buttonWithConfiguration:configuration primaryAction:nil];
    [button setAlpha:CartoucheInPlaceHomeOpacity];
    [button setAccessibilityLabel:label];
    [button setAccessibilityIdentifier:@"game.home"];
    [button setTranslatesAutoresizingMaskIntoConstraints:NO];
    return button;
}

id CartoucheInPlaceHomeMakeHint(NSString *text) {
    Class viewClass = NSClassFromString(@"UIView");
    Class labelClass = NSClassFromString(@"UILabel");
    NSString *style = CartoucheUIKitName("UIFontTextStyleSubheadline");
    if (!viewClass || !labelClass || !style || !NSClassFromString(@"UIColor") || !NSClassFromString(@"UIFont")
        || !NSClassFromString(@"NSLayoutConstraint")) return nil;
    // As CartoucheGameScreen.showHint makes the console's.
    id<CartoucheUIKit> hint = [[viewClass alloc] init];
    [hint setBackgroundColor:CartoucheInPlaceHomeColor(0, 0.65)];
    id<CartoucheUIKit> layer = [hint layer];
    [layer setCornerRadius:14];
    [layer setCornerCurve:@"continuous"];
    [hint setUserInteractionEnabled:NO];
    [hint setTranslatesAutoresizingMaskIntoConstraints:NO];
    id<CartoucheUIKit> label = [[labelClass alloc] init];
    [label setText:text];
    [label setFont:[CartoucheUIKitClass(@"UIFont") preferredFontForTextStyle:style]];
    [label setTextColor:CartoucheInPlaceHomeColor(1, 1)];
    [label setNumberOfLines:3];
    [label setTextAlignment:CartoucheUIKitTextCentered];
    [label setTranslatesAutoresizingMaskIntoConstraints:NO];
    [hint addSubview:label];
    [CartoucheUIKitClass(@"NSLayoutConstraint") activateConstraints:@[
        [[label leadingAnchor] constraintEqualToAnchor:[hint leadingAnchor] constant:14],
        [[label trailingAnchor] constraintEqualToAnchor:[hint trailingAnchor] constant:-14],
        [[label topAnchor] constraintEqualToAnchor:[hint topAnchor] constant:8],
        [[label bottomAnchor] constraintEqualToAnchor:[hint bottomAnchor] constant:-8],
    ]];
    return hint;
}

void CartoucheInPlaceHomeAddButton(id button, id view) {
    [(id<CartoucheUIKit>)view addSubview:button];
    [CartoucheUIKitClass(@"NSLayoutConstraint") activateConstraints:@[
        [[(id<CartoucheUIKit>)button centerXAnchor] constraintEqualToAnchor:[(id<CartoucheUIKit>)view centerXAnchor]],
        [[(id<CartoucheUIKit>)button bottomAnchor]
            constraintEqualToAnchor:[[(id<CartoucheUIKit>)view safeAreaLayoutGuide] bottomAnchor] constant:-2],
        [[(id<CartoucheUIKit>)button heightAnchor] constraintGreaterThanOrEqualToConstant:30],
    ]];
}

void CartoucheInPlaceHomeAddHint(id hint, id button, id view) {
    [(id<CartoucheUIKit>)view addSubview:hint];
    [CartoucheUIKitClass(@"NSLayoutConstraint") activateConstraints:@[
        [[(id<CartoucheUIKit>)hint centerXAnchor] constraintEqualToAnchor:[(id<CartoucheUIKit>)view centerXAnchor]],
        [[(id<CartoucheUIKit>)hint bottomAnchor] constraintEqualToAnchor:[(id<CartoucheUIKit>)button topAnchor] constant:-10],
        [[(id<CartoucheUIKit>)hint widthAnchor]
            constraintLessThanOrEqualToAnchor:[(id<CartoucheUIKit>)view widthAnchor] constant:-40],
    ]];
}

/// VIEW goes to ALPHA over DURATION seconds, still taking touches.
static void CartoucheInPlaceHomeFade(id view, double alpha, NSTimeInterval duration, void (^after)(void)) {
    [CartoucheUIKitClass(@"UIView") animateWithDuration:duration delay:0
                                                options:CartoucheUIKitFromCurrentState | CartoucheUIKitAllowInteraction
                                             animations:^{ [(id<CartoucheUIKit>)view setAlpha:alpha]; }
                                             completion:^(BOOL finished) { if (after) after(); }];
}

/// A line over the button for a few seconds, in place of the one there, if
/// one shows.
static void CartoucheInPlaceHomeTell(NSString *text) {
    [(id<CartoucheUIKit>)shownHint removeFromSuperview];
    shownHint = nil;
    id view = [(id<CartoucheUIKit>)homeButton superview];
    id hint = view ? CartoucheInPlaceHomeMakeHint(text) : nil;
    if (!hint) return;
    shownHint = hint;
    CartoucheInPlaceHomeAddHint(hint, homeButton, view);
    __weak id weakHint = hint;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        id gone = weakHint;
        if (!gone) return;
        CartoucheInPlaceHomeFade(gone, 0, 0.4, ^{
            [(id<CartoucheUIKit>)gone removeFromSuperview];
            if (shownHint == gone) shownHint = nil;
        });
    });
}

static void CartoucheInPlaceHomeSetShows(BOOL show) {
    if (show == shows || !homeButton) return;
    shows = show;
    CartoucheInPlaceHomeFade(homeButton, show ? CartoucheInPlaceHomeOpacity : CartoucheInPlaceHomeFadedOpacity,
                             show ? 0.2 : 0.5, nil);
}

/// The button shows for 3 seconds at the least, then fades away, unless
/// something keeps it: under a screen of Cartouche's, it waits.
static void CartoucheInPlaceHomeShow(void) {
    uint64_t generation = ++fadeGeneration;
    if (!homeButton) return;
    CartoucheInPlaceHomeSetShows(YES);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(CartoucheInPlaceHomeStays * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (generation != fadeGeneration || !homeButton || CartoucheInPlaceHomeIsKept()) return;
        if (CartoucheInPlaceIsPaused()) {
            CartoucheInPlaceHomeShow();
            return;
        }
        CartoucheInPlaceHomeSetShows(NO);
        if (!fadesText) return;
        CartoucheInPlaceHomeTell(fadesText);
        fadesText = nil;
    });
}

/// The button over the game's window, once nxnative has made it.
static BOOL CartoucheInPlaceHomePlace(void) {
    id window = CartoucheInPlaceGameWindow();
    if (!window) return NO;
    if (homeButton && [(id<CartoucheUIKit>)homeButton superview] == window) return YES;
    [(id<CartoucheUIKit>)homeButton removeFromSuperview];
    id<CartoucheUIKit> button = CartoucheInPlaceHomeMakeButton(buttonLabel);
    if (!button) return NO;
    if (!touches) touches = [[CartoucheInPlaceHomeTouches alloc] init];
    [button addTarget:touches action:@selector(began:) forControlEvents:CartoucheUIKitTouchDown];
    [button addTarget:touches action:@selector(ended:) forControlEvents:CartoucheUIKitPrimaryAction];
    [button addTarget:touches action:@selector(left:) forControlEvents:CartoucheUIKitTouchUpOutside | CartoucheUIKitTouchCancel];
    CartoucheInPlaceHomeAddButton(button, window);
    homeButton = button;
    shows = YES;
    return YES;
}

@implementation CartoucheInPlaceHomeTouches

/// A touch on the button begins: it shows again, and again for a while if
/// it shows.
- (void)began:(id)button {
    touchBringsItBack = !shows;
    CartoucheInPlaceHomeShow();
}

/// A touch on the button ends on it: Cartouche, unless the touch began
/// while the button had faded away, which only brought it back.
- (void)ended:(id)button {
    if (touchBringsItBack) {
        touchBringsItBack = NO;
        return;
    }
    CartoucheInPlaceHomeAsk(CartoucheInPlaceHomeWayButton);
}

- (void)left:(id)button {
    touchBringsItBack = NO;
}

@end

// MARK: The pause and the way back

id CartoucheInPlaceHomeView(NSString *game, NSString *message, NSString *resume, NSString *leave,
                            void (^resumed)(void), void (^left)(void)) {
    return CartoucheInPlaceView(@"house.fill", game, message, @[
        [CartoucheInPlaceChoice choiceWithTitle:resume action:resumed],
        [CartoucheInPlaceChoice choiceWithTitle:leave action:left],
    ]);
}

/// The game ends, and Cartouche opens again, once for the way back
/// GENERATION.
static void CartoucheInPlaceHomeEndGame(uint64_t generation) {
    if (generation != leaveGeneration) return;
    leaveGeneration++;
    CartoucheInPlaceViewWait(homeView, leavingText);
    if (pausedChanged) pausedChanged(NO);
    CartoucheInPlaceEndGame(@"left");
    NSLog(@"[Cartouche] the game ends, and Cartouche opens again");
    if (leaveGame) leaveGame();
}

/// DO, on the main queue, SECONDS from now, unless the way back GENERATION
/// is over.
static void CartoucheInPlaceHomeAfter(int seconds, uint64_t generation, void (^does)(void)) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, seconds * (int64_t)NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        if (generation == leaveGeneration) does();
    });
}

/// The game has saved for SECONDS: every second that it is in front
/// counts, since it sleeps behind another app.
static void CartoucheInPlaceHomeSaveGoesOn(int seconds, uint64_t generation) {
    if (seconds == CartoucheInPlaceHomePatience) {
        NSLog(@"[Cartouche] the game has not saved in time");
        CartoucheInPlaceHomeEndGame(generation);
        return;
    }
    CartoucheInPlaceHomeAfter(1, generation, ^{
        BOOL counts = CartoucheInPlaceIsInFront();
        if (counts && seconds + 1 == CartoucheInPlaceHomeOffersToLeave) {
            CartoucheInPlaceViewOffer(homeView, [CartoucheInPlaceChoice choiceWithTitle:buttonLabel action:^{
                NSLog(@"[Cartouche] the player does not wait for the game to save");
                CartoucheInPlaceHomeEndGame(generation);
            }]);
        }
        CartoucheInPlaceHomeSaveGoesOn(counts ? seconds + 1 : seconds, generation);
    });
}

/// Back to Cartouche: the game ends, once it has saved if it is one of
/// those that save as they end, and Cartouche opens again.
static void CartoucheInPlaceHomeLeave(void) {
    if (!pausedByHome || leaving) return;
    leaving = YES;
    uint64_t generation = ++leaveGeneration;
    NSLog(@"[Cartouche] the player goes back to Cartouche");
    CartoucheInPlaceViewWait(homeView, leavingText);
    __block BOOL saves = NO;
    askGame(^{
        dispatch_async(dispatch_get_main_queue(), ^{
            if (generation != leaveGeneration || saves) return;
            saves = YES;
            // It saves only while it runs.
            CartoucheInPlaceViewWait(homeView, savingText);
            CartoucheInPlaceRunUnderScreen();
            CartoucheInPlaceHomeSaveGoesOn(0, generation);
        });
    }, ^{
        dispatch_async(dispatch_get_main_queue(), ^{
            CartoucheInPlaceHomeEndGame(generation);
        });
    });
    CartoucheInPlaceHomeAfter(CartoucheInPlaceHomeAnswer, generation, ^{
        if (saves) return;
        NSLog(@"[Cartouche] the game does not say whether it saves before it ends");
        CartoucheInPlaceHomeEndGame(generation);
    });
}

void CartoucheInPlaceHomeAsk(CartoucheInPlaceHomeWay way) {
    if (!following || leaving || CartoucheInPlaceIsPaused()) return;
    NSString *by = way == CartoucheInPlaceHomeWayButton ? @"button"
        : way == CartoucheInPlaceHomeWayController ? @"controller" : @"sticks";
    id view = CartoucheInPlaceHomeView(gameName, messageText, resumeText, buttonLabel, ^{
        CartoucheInPlaceHomeResume();
    }, ^{
        CartoucheInPlaceHomeLeave();
    });
    if (!view || !CartoucheInPlacePause(view, recordPath, @{@"by": by})) return;
    pausedByHome = YES;
    homeView = view;
    NSLog(@"[Cartouche] the player asked for Cartouche (%@): the game paused in its place, until the player resumes it or goes back to Cartouche",
          by);
    if (pausedChanged) pausedChanged(YES);
}

void CartoucheInPlaceHomeResume(void) {
    if (!pausedByHome || leaving) return;
    pausedByHome = NO;
    homeView = nil;
    NSTimeInterval seconds = CartoucheInPlaceComeBack(@"resume");
    // Without a controller, played on the screen, until one connects.
    CartoucheControllerPausePlayedOn();
    NSLog(@"[Cartouche] the game comes back after %.0f seconds paused by its Home button", seconds);
    if (pausedChanged) pausedChanged(NO);
    CartoucheInPlaceHomeShow();
}

void CartoucheInPlaceHomeSticks(BOOL held) {
    uint64_t generation = ++holdGeneration;
    if (!held || !following) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(CartoucheInPlaceHomeHoldDelay * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (generation == holdGeneration) CartoucheInPlaceHomeAsk(CartoucheInPlaceHomeWaySticks);
    });
}

void CartoucheInPlaceHomeHasSticks(void) {
    hasSticks = YES;
    // Once the button is there, whose place it shows over.
    if (!sticksText || !homeButton || pausedByHome) return;
    NSString *text = sticksText;
    sticksText = nil;
    CartoucheInPlaceHomeTell(text);
}

void CartoucheInPlaceHomeMove(CartoucheInPlaceMove move) {
    // Once the player goes back to Cartouche, only what the screen offers
    // to one who does not wait: a screen that waits takes nothing.
    if (pausedByHome) CartoucheInPlaceViewMove(homeView, move);
}

// MARK: The game followed

BOOL CartoucheInPlaceHomeFollow(id scene, id delegate, NSString *home, void (^paused)(BOOL),
                                void (^ask)(void (^)(void), void (^)(void)), void (^leave)(void)) {
    CartoucheInPlaceHomeEnd();
    NSDictionary *plist = [NSDictionary dictionaryWithContentsOfFile:[home stringByAppendingPathComponent:CartoucheInPlaceHomeFile]];
    if (![plist isKindOfClass:NSDictionary.class]) plist = nil;
    NSString *(^text)(NSString *) = ^NSString *(NSString *key) {
        id value = plist[key];
        return [value isKindOfClass:NSString.class] && [value length] ? value : nil;
    };
    if (!CartoucheInPlaceHomeMakeButton(@"") || !CartoucheInPlaceFollow(scene, delegate)) return NO;
    gameName = text(@"game");
    // In English without the file, as after an older Cartouche started the
    // game.
    buttonLabel = text(@"back") ?: @"Back to Cartouche";
    messageText = text(@"message") ?: @"Paused. Going back to Cartouche closes this game: progress since it last saved will be lost.";
    resumeText = text(@"resume") ?: @"Resume";
    leavingText = text(@"leaving") ?: @"Opening Cartouche…";
    savingText = text(@"saving") ?: @"The game is saving before it closes. This takes 15 seconds at most.";
    fadesText = text(@"fades");
    sticksText = text(@"sticks");
    recordPath = [home stringByAppendingPathComponent:CartoucheInPlaceHomeRecordFile];
    pausedChanged = [paused copy];
    askGame = [ask copy];
    leaveGame = [leave copy];
    following = YES;
    // The button stays while VoiceOver or Switch Control runs.
    NSMutableArray *observers = [NSMutableArray array];
    for (NSString *name in @[CartoucheUIKitName("UIAccessibilityVoiceOverStatusDidChangeNotification") ?: @"",
                             CartoucheUIKitName("UIAccessibilitySwitchControlStatusDidChangeNotification") ?: @""]) {
        if (!name.length) continue;
        [observers addObject:[NSNotificationCenter.defaultCenter addObserverForName:name object:nil
                                                                              queue:NSOperationQueue.mainQueue
                                                                         usingBlock:^(NSNotification *note) {
            CartoucheInPlaceHomeShow();
        }]];
    }
    assistiveObservers = observers;
    CartoucheInPlaceHomeCameToFront();
    return YES;
}

void CartoucheInPlaceHomeCameToFront(void) {
    if (!following || pausedByHome || !CartoucheInPlaceHomePlace()) return;
    CartoucheInPlaceHomeShow();
    if (hasSticks) CartoucheInPlaceHomeHasSticks();
}

BOOL CartoucheInPlaceHomeIsPaused(void) {
    return pausedByHome;
}

id CartoucheInPlaceHomeButton(void) {
    return homeButton;
}

id CartoucheInPlaceHomeHint(void) {
    return shownHint;
}

BOOL CartoucheInPlaceHomeShows(void) {
    return homeButton && shows;
}

void CartoucheInPlaceHomeEnd(void) {
    if (pausedByHome) CartoucheInPlaceEnd();
    pausedByHome = NO;
    leaving = NO;
    homeView = nil;
    following = NO;
    fadeGeneration++;
    holdGeneration++;
    leaveGeneration++;
    for (id observer in assistiveObservers) [NSNotificationCenter.defaultCenter removeObserver:observer];
    assistiveObservers = nil;
    [(id<CartoucheUIKit>)shownHint removeFromSuperview];
    [(id<CartoucheUIKit>)homeButton removeFromSuperview];
    shownHint = nil;
    homeButton = nil;
    shows = NO;
    touchBringsItBack = NO;
    hasSticks = NO;
    pausedChanged = nil;
    askGame = nil;
    leaveGame = nil;
    fadesText = nil;
    sticksText = nil;
    recordPath = nil;
}
