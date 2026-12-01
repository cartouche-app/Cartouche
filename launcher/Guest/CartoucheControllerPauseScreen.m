//
//  CartoucheControllerPauseScreen.m
//  Cartouche
//
//  A game started in Cartouche's place that loses its last controller
//  while the player plays pauses 3 seconds later, and Cartouche's own
//  screen shows over it, which says that the controller disconnected; a
//  controller that connects again brings the game back, and so does Resume
//  on the screen, the player playing on the screen from then on, until a
//  controller connects (docs/decisions/207.md). Behind the console, the
//  console does it (CartoucheControllerPause in CartoucheGamepad.swift,
//  docs/decisions/166.md); in Cartouche's place, the game is Cartouche's
//  own process, and nothing of Cartouche's console runs while it plays, so
//  this does it from inside the game. The rule is CartoucheControllerLoss's,
//  the same as behind the console: 3 seconds without a controller pause a
//  game that had one; a controller back within them pauses nothing; a game
//  played on the screen alone never pauses for one; the player's switch,
//  System › While a game runs, turns it off. One more step here: a game
//  that comes back to the front without the controller it had, which went
//  while the iPhone was locked or another app was open, counts its 3
//  seconds from then, as iOS gives it back to the player at once.
//
//  The pause is nxnative's own, as behind the console: the game's scene
//  goes to the background, where nxnative stops the game's sound, freezes
//  its clock and holds its GPU work (front_ios.m, front_ios_focus_event),
//  and comes back as it does. Its scene delegate (main.m, SceneDelegate)
//  hears from this what iOS says as the player leaves the game, its scene
//  resigning active then entering the background, while the game's process
//  stays in front; while the game is paused, what iOS says of the scene
//  waits, and the game hears the scene's state when it comes back: the
//  calls of iOS to the delegate go through this file's.
//
//  The screen is a window of its own over the game, in the game's scene,
//  above nxnative's windows: Cartouche's stage, dimmed over the game's last
//  picture, the game's name, the words Cartouche wrote in the game's data
//  folder as Play started it, in Cartouche's language
//  (launcher/Sources/CartoucheControllerPauseInPlace.swift), and Resume.
//  It turns as the game's own screen turns, keeps the status bar hidden as
//  the game does, and is VoiceOver's alone while it shows.
//
//  Each pause goes in the game's log, nxnative's log.txt, whose standard
//  error it is, and in a record in the game's data folder, as it begins,
//  every 15 seconds and as it ends, which Cartouche reads as it opens again
//  after the game, for its journal and the measurements
//  (CartoucheTelemetry.notePausesInPlace).
//
//  app/scripts/prepare.sh copies this folder into LiveContainer's Tweaks
//  folder, which builds into LiveContainerShared, loaded in every
//  LiveContainer process before UIKit: like CartoucheUprightGame.m, this
//  file finds UIKit's classes and names at run time, and links neither UIKit
//  nor GameController. CartoucheControllerPause.m starts it in a game in
//  Cartouche's place. It needs neither LiveContainer nor a game, so that the
//  launcher's harness runs it in a scene of its own, with a scene delegate
//  of its own (launcher/Harness/Tests/InPlacePauseTests.swift), and its
//  gallery shows the screen.
//

@import Foundation;
#include <dlfcn.h>
#include <objc/runtime.h>
#include <time.h>
#import "CartoucheControllerPauseScreen.h"

NSString *const CartoucheControllerPauseFile = @"Library/Cartouche/ControllerPause.plist";
NSString *const CartoucheControllerPauseRecordFile = @"Library/Cartouche/ControllerPauses.plist";
const NSTimeInterval CartoucheControllerPauseDelay = 3;

// UIKit's, as its headers number them.
static const NSInteger CartouchePauseSceneActive = 0;            // UISceneActivationStateForegroundActive
static const NSInteger CartouchePauseSceneInactive = 1;          // UISceneActivationStateForegroundInactive
static const NSUInteger CartouchePauseAllButUpsideDown = 26;     // UIInterfaceOrientationMaskAllButUpsideDown
static const NSInteger CartouchePauseVertical = 1;               // UILayoutConstraintAxisVertical
static const NSInteger CartouchePauseCentered = 3;               // UIStackViewAlignmentCenter
static const NSInteger CartouchePauseTextCentered = 1;           // NSTextAlignmentCenter
static const NSInteger CartouchePauseCapsule = 4;                // UIButtonConfigurationCornerStyleCapsule
static const NSInteger CartouchePauseLarge = 3;                  // UIButtonConfigurationSizeLarge
static const NSUInteger CartouchePausePrimaryAction = 1 << 13;   // UIControlEventPrimaryActionTriggered
static const uint32_t CartouchePauseBold = 1 << 1;               // UIFontDescriptorTraitBold

// The calls this file makes on UIKit's objects, found at run time. A
// CGFloat is a double on every device iOS 15 runs on.
@protocol CartouchePauseUIKit
- (NSInteger)activationState;                            // UIScene
- (NSArray *)windows;                                    // UIWindowScene
- (instancetype)initWithWindowScene:(id)scene;           // UIWindow
- (void)setWindowLevel:(double)level;
- (void)setRootViewController:(id)controller;
- (id)rootViewController;
- (void)setHidden:(BOOL)hidden;
- (BOOL)isHidden;
- (NSUInteger)supportedInterfaceOrientations;            // UIViewController
- (void)setView:(id)view;
- (void)setNeedsStatusBarAppearanceUpdate;
- (void)setNeedsUpdateOfSupportedInterfaceOrientations;
- (void)setBackgroundColor:(id)color;                    // UIView
- (void)addSubview:(id)view;
- (void)setTranslatesAutoresizingMaskIntoConstraints:(BOOL)translates;
- (void)setAccessibilityViewIsModal:(BOOL)modal;
- (void)setTintColor:(id)color;
- (id)safeAreaLayoutGuide;
- (id)centerXAnchor;
- (id)centerYAnchor;
- (id)leadingAnchor;
- (id)trailingAnchor;
- (id)widthAnchor;
- (id)topAnchor;
- (id)bottomAnchor;
- (id)constraintEqualToAnchor:(id)anchor;                // NSLayoutAnchor
- (id)constraintLessThanOrEqualToAnchor:(id)anchor;
- (id)constraintGreaterThanOrEqualToAnchor:(id)anchor constant:(double)constant;
- (id)constraintLessThanOrEqualToAnchor:(id)anchor constant:(double)constant;
- (id)constraintLessThanOrEqualToConstant:(double)constant;
- (instancetype)initWithImage:(id)image;                 // UIImageView
- (void)setText:(NSString *)text;                        // UILabel
- (void)setTextColor:(id)color;
- (void)setFont:(id)font;
- (void)setNumberOfLines:(NSInteger)lines;
- (void)setTextAlignment:(NSInteger)alignment;
- (void)setAdjustsFontForContentSizeCategory:(BOOL)adjusts;
- (instancetype)initWithArrangedSubviews:(NSArray *)views;   // UIStackView
- (void)setAxis:(NSInteger)axis;
- (void)setAlignment:(NSInteger)alignment;
- (void)setSpacing:(double)spacing;
- (void)setCustomSpacing:(double)spacing afterView:(id)view;
- (void)setTitle:(NSString *)title;                      // UIButtonConfiguration
- (void)setBaseBackgroundColor:(id)color;
- (void)setBaseForegroundColor:(id)color;
- (void)setCornerStyle:(NSInteger)style;
- (void)setButtonSize:(NSInteger)size;
- (void)addTarget:(id)target action:(SEL)action forControlEvents:(NSUInteger)events;   // UIControl
- (id)fontDescriptor;                                    // UIFont
- (id)fontDescriptorWithSymbolicTraits:(uint32_t)traits; // UIFontDescriptor
@end

// The class methods, on UIKit's classes.
@protocol CartouchePauseUIKitClasses
+ (id)colorWithRed:(double)red green:(double)green blue:(double)blue alpha:(double)alpha;   // UIColor
+ (id)whiteColor;
+ (id)colorWithWhite:(double)white alpha:(double)alpha;
+ (id)preferredFontForTextStyle:(NSString *)style;       // UIFont
+ (id)fontWithDescriptor:(id)descriptor size:(double)size;
+ (id)systemImageNamed:(NSString *)name withConfiguration:(id)configuration;   // UIImage
+ (id)configurationWithPointSize:(double)size;           // UIImageSymbolConfiguration
+ (id)filledButtonConfiguration;                         // UIButtonConfiguration
+ (id)buttonWithConfiguration:(id)configuration primaryAction:(id)action;   // UIButton
+ (void)activateConstraints:(NSArray *)constraints;      // NSLayoutConstraint
@end

/// What Resume calls, kept with its button.
@interface CartoucheControllerPauseAction : NSObject
@property (nonatomic, copy) void (^action)(void);
- (void)fire:(id)sender;
@end

@implementation CartoucheControllerPauseAction
- (void)fire:(id)sender {
    if (self.action) self.action();
}
@end

static char CartouchePauseActionKey;

typedef void (*CartouchePauseCall)(id, SEL, id);

// The game followed.
static BOOL following;
static id gameScene;
static id gameDelegate;
static NSString *gameName;
static NSString *messageText;
static NSString *resumeText;
static NSString *recordPath;
// The rule, CartoucheControllerLoss's.
static NSUInteger controllerCount;
static BOOL inFrontNow;
static BOOL hadController;
/// Since when the game on screen has had no controller, after it had one,
/// in nanoseconds of uptime; 0 while it has one.
static uint64_t lostSince;
static uint64_t lookGeneration;
/// When the game paused for its controller, while it stays paused.
static NSDate *pausedAt;
static dispatch_source_t recordTimer;
// The game's scene delegate's calls, through this file's.
static Class hookedClass;
static CartouchePauseCall resignActive;
static CartouchePauseCall enterBackground;
static CartouchePauseCall enterForeground;
static CartouchePauseCall becomeActive;
/// While the game is paused, nxnative's scene stays in the background,
/// whatever iOS says.
static BOOL held;
/// What the game's scene delegate last heard: 3 active, 2 in front but not
/// active, 1 in the background.
static int told;
static id pauseWindow;

static uint64_t CartouchePauseNow(void) {
    return clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
}

/// One of UIKit's names, as UIKit itself holds it.
static NSString *CartouchePauseUIKitName(const char *symbol) {
    NSString *__unsafe_unretained *name = (NSString *__unsafe_unretained *)dlsym(RTLD_DEFAULT, symbol);
    return name ? *name : nil;
}

// MARK: The game's scene delegate

static void CartouchePauseResignActive(id self, SEL _cmd, id scene) {
    if (scene == gameScene) {
        if (held) return;
        told = 2;
    }
    if (resignActive) resignActive(self, _cmd, scene);
}

static void CartouchePauseEnterBackground(id self, SEL _cmd, id scene) {
    if (scene == gameScene) {
        if (held) return;
        told = 1;
    }
    if (enterBackground) enterBackground(self, _cmd, scene);
}

static void CartouchePauseEnterForeground(id self, SEL _cmd, id scene) {
    if (scene == gameScene) {
        if (held) return;
        told = 2;
    }
    if (enterForeground) enterForeground(self, _cmd, scene);
}

static void CartouchePauseBecomeActive(id self, SEL _cmd, id scene) {
    if (scene == gameScene) {
        if (held) return;
        told = 3;
    }
    if (becomeActive) becomeActive(self, _cmd, scene);
}

/// The scene delegate's calls of DELEGATE's class through this file's,
/// once: those it has. NO for another class than the one before.
static BOOL CartouchePauseHook(id delegate) {
    Class delegateClass = object_getClass(delegate);
    if (hookedClass) return hookedClass == delegateClass;
    struct { SEL selector; IMP replacement; CartouchePauseCall *original; } calls[] = {
        {@selector(sceneWillResignActive:), (IMP)CartouchePauseResignActive, &resignActive},
        {@selector(sceneDidEnterBackground:), (IMP)CartouchePauseEnterBackground, &enterBackground},
        {@selector(sceneWillEnterForeground:), (IMP)CartouchePauseEnterForeground, &enterForeground},
        {@selector(sceneDidBecomeActive:), (IMP)CartouchePauseBecomeActive, &becomeActive},
    };
    for (size_t index = 0; index < sizeof(calls) / sizeof(calls[0]); index++) {
        Method method = class_getInstanceMethod(delegateClass, calls[index].selector);
        if (method) *calls[index].original = (CartouchePauseCall)method_setImplementation(method, calls[index].replacement);
    }
    hookedClass = delegateClass;
    return YES;
}

/// What iOS says of the game's scene now: 3 active, 2 in front but not
/// active, 1 in the background or not attached.
static int CartouchePauseSceneLevel(void) {
    NSInteger state = [(id<CartouchePauseUIKit>)gameScene activationState];
    return state == CartouchePauseSceneActive ? 3 : state == CartouchePauseSceneInactive ? 2 : 1;
}

/// Tells the game's scene delegate, step by step, as iOS would, that its
/// scene is at LEVEL.
static void CartouchePauseTell(int level) {
    id delegate = gameDelegate;
    id scene = gameScene;
    if (!delegate || !scene) return;
    while (told != level) {
        if (told > level) {
            if (told == 3) {
                told = 2;
                if (resignActive) resignActive(delegate, @selector(sceneWillResignActive:), scene);
            } else {
                told = 1;
                if (enterBackground) enterBackground(delegate, @selector(sceneDidEnterBackground:), scene);
            }
        } else if (told == 1) {
            told = 2;
            if (enterForeground) enterForeground(delegate, @selector(sceneWillEnterForeground:), scene);
        } else {
            told = 3;
            if (becomeActive) becomeActive(delegate, @selector(sceneDidBecomeActive:), scene);
        }
    }
}

// MARK: The screen

/// -[CartoucheControllerPauseViewController supportedInterfaceOrientations]:
/// the game's own, so that the screen turns as the game does.
static NSUInteger CartouchePauseOrientations(id self, SEL _cmd) {
    for (id window in [(id<CartouchePauseUIKit>)gameScene windows]) {
        if (window == pauseWindow) continue;
        id root = [(id<CartouchePauseUIKit>)window rootViewController];
        if (root && root != self) return [(id<CartouchePauseUIKit>)root supportedInterfaceOrientations];
    }
    return CartouchePauseAllButUpsideDown;
}

static BOOL CartouchePauseYes(id self, SEL _cmd) {
    return YES;
}

static BOOL CartouchePauseNo(id self, SEL _cmd) {
    return NO;
}

/// The screen's view controller, a UIViewController of UIKit's made here at
/// run time.
static Class CartouchePauseControllerClass(void) {
    static Class controllerClass;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Class base = NSClassFromString(@"UIViewController");
        if (!base) return;
        Class made = objc_allocateClassPair(base, "CartoucheControllerPauseViewController", 0);
        if (!made) {
            controllerClass = NSClassFromString(@"CartoucheControllerPauseViewController");
            return;
        }
        char orientations[8], yes[8];
        snprintf(orientations, sizeof(orientations), "%s@:", @encode(NSUInteger));
        snprintf(yes, sizeof(yes), "%s@:", @encode(BOOL));
        class_addMethod(made, NSSelectorFromString(@"supportedInterfaceOrientations"), (IMP)CartouchePauseOrientations, orientations);
        class_addMethod(made, NSSelectorFromString(@"prefersStatusBarHidden"), (IMP)CartouchePauseYes, yes);
        class_addMethod(made, NSSelectorFromString(@"prefersHomeIndicatorAutoHidden"), (IMP)CartouchePauseNo, yes);
        objc_registerClassPair(made);
        controllerClass = made;
    });
    return controllerClass;
}

/// A label of the screen: TEXT in the text style STYLE, BOLD or not, in
/// COLOR, centred, on as many lines as it takes, and as large as the player
/// set the text.
static id CartouchePauseLabel(NSString *text, NSString *style, BOOL bold, id color) {
    Class labelClass = NSClassFromString(@"UILabel");
    Class fontClass = NSClassFromString(@"UIFont");
    id<CartouchePauseUIKit> label = [[labelClass alloc] init];
    id font = [(Class<CartouchePauseUIKitClasses>)fontClass preferredFontForTextStyle:style];
    if (bold) {
        id descriptor = [[(id<CartouchePauseUIKit>)font fontDescriptor] fontDescriptorWithSymbolicTraits:CartouchePauseBold];
        if (descriptor) font = [(Class<CartouchePauseUIKitClasses>)fontClass fontWithDescriptor:descriptor size:0];
    }
    [label setText:text];
    [label setFont:font];
    [label setAdjustsFontForContentSizeCategory:YES];
    [label setTextColor:color];
    [label setTextAlignment:CartouchePauseTextCentered];
    [label setNumberOfLines:0];
    [label setTranslatesAutoresizingMaskIntoConstraints:NO];
    return label;
}

id CartoucheControllerPauseView(NSString *game, NSString *message, NSString *resume, void (^action)(void)) {
    Class viewClass = NSClassFromString(@"UIView");
    Class stackClass = NSClassFromString(@"UIStackView");
    Class imageViewClass = NSClassFromString(@"UIImageView");
    Class<CartouchePauseUIKitClasses> colorClass = (Class<CartouchePauseUIKitClasses>)NSClassFromString(@"UIColor");
    Class<CartouchePauseUIKitClasses> imageClass = (Class<CartouchePauseUIKitClasses>)NSClassFromString(@"UIImage");
    Class<CartouchePauseUIKitClasses> symbolClass =
        (Class<CartouchePauseUIKitClasses>)NSClassFromString(@"UIImageSymbolConfiguration");
    Class<CartouchePauseUIKitClasses> configurationClass =
        (Class<CartouchePauseUIKitClasses>)NSClassFromString(@"UIButtonConfiguration");
    Class<CartouchePauseUIKitClasses> buttonClass = (Class<CartouchePauseUIKitClasses>)NSClassFromString(@"UIButton");
    Class<CartouchePauseUIKitClasses> constraintClass =
        (Class<CartouchePauseUIKitClasses>)NSClassFromString(@"NSLayoutConstraint");
    NSString *titleStyle = CartouchePauseUIKitName("UIFontTextStyleTitle2");
    NSString *bodyStyle = CartouchePauseUIKitName("UIFontTextStyleBody");
    if (!viewClass || !stackClass || !imageViewClass || !colorClass || !imageClass || !symbolClass || !configurationClass
        || !buttonClass || !constraintClass || !NSClassFromString(@"UILabel") || !NSClassFromString(@"UIFont")
        || !titleStyle || !bodyStyle) {
        return nil;
    }
    // Cartouche's colours (CartoucheTheme.swift): its stage, dimmed over
    // the game's last picture, its indigo and its pink.
    id stage = [colorClass colorWithRed:0.035 green:0.039 blue:0.067 alpha:0.86];
    id indigo = [colorClass colorWithRed:0.310 green:0.275 blue:0.898 alpha:1];
    id pink = [colorClass colorWithRed:0.925 green:0.282 blue:0.600 alpha:1];
    id white = [colorClass whiteColor];
    id secondary = [colorClass colorWithWhite:1 alpha:0.68];

    id<CartouchePauseUIKit> root = [[viewClass alloc] init];
    [root setBackgroundColor:stage];
    [root setAccessibilityViewIsModal:YES];

    id symbol = [imageClass systemImageNamed:@"gamecontroller.fill" withConfiguration:[symbolClass configurationWithPointSize:44]];
    id<CartouchePauseUIKit> icon = [[imageViewClass alloc] initWithImage:symbol];
    [icon setTintColor:pink];
    [icon setTranslatesAutoresizingMaskIntoConstraints:NO];

    NSMutableArray *views = [NSMutableArray arrayWithObject:icon];
    id title = game.length ? CartouchePauseLabel(game, titleStyle, YES, white) : nil;
    if (title) [views addObject:title];
    id text = CartouchePauseLabel(message, bodyStyle, NO, secondary);
    [views addObject:text];

    id<CartouchePauseUIKit> configuration = [configurationClass filledButtonConfiguration];
    [configuration setTitle:resume];
    [configuration setBaseBackgroundColor:indigo];
    [configuration setBaseForegroundColor:white];
    [configuration setCornerStyle:CartouchePauseCapsule];
    [configuration setButtonSize:CartouchePauseLarge];
    id<CartouchePauseUIKit> button = [buttonClass buttonWithConfiguration:configuration primaryAction:nil];
    CartoucheControllerPauseAction *target = [[CartoucheControllerPauseAction alloc] init];
    target.action = action;
    [button addTarget:target action:@selector(fire:) forControlEvents:CartouchePausePrimaryAction];
    // The button keeps what it calls.
    objc_setAssociatedObject(button, &CartouchePauseActionKey, target, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [button setTranslatesAutoresizingMaskIntoConstraints:NO];
    [views addObject:button];

    id<CartouchePauseUIKit> stack = [[stackClass alloc] initWithArrangedSubviews:views];
    [stack setAxis:CartouchePauseVertical];
    [stack setAlignment:CartouchePauseCentered];
    [stack setSpacing:12];
    [stack setCustomSpacing:18 afterView:icon];
    [stack setCustomSpacing:28 afterView:text];
    [stack setTranslatesAutoresizingMaskIntoConstraints:NO];
    [root addSubview:stack];

    id<CartouchePauseUIKit> safe = [root safeAreaLayoutGuide];
    NSMutableArray *constraints = [NSMutableArray arrayWithArray:@[
        [[stack centerXAnchor] constraintEqualToAnchor:[root centerXAnchor]],
        [[stack centerYAnchor] constraintEqualToAnchor:[safe centerYAnchor]],
        [[stack widthAnchor] constraintLessThanOrEqualToConstant:440],
        [[stack leadingAnchor] constraintGreaterThanOrEqualToAnchor:[safe leadingAnchor] constant:24],
        [[stack trailingAnchor] constraintLessThanOrEqualToAnchor:[safe trailingAnchor] constant:-24],
        [[stack topAnchor] constraintGreaterThanOrEqualToAnchor:[safe topAnchor] constant:16],
        [[stack bottomAnchor] constraintLessThanOrEqualToAnchor:[safe bottomAnchor] constant:-16],
        [[(id<CartouchePauseUIKit>)text widthAnchor] constraintLessThanOrEqualToAnchor:[stack widthAnchor]],
    ]];
    if (title) [constraints addObject:[[(id<CartouchePauseUIKit>)title widthAnchor] constraintLessThanOrEqualToAnchor:[stack widthAnchor]]];
    [constraintClass activateConstraints:constraints];
    return root;
}

/// The level of the screen's window: over nxnative's windows and its
/// alerts.
static double CartouchePauseWindowLevel(void) {
    double *alert = (double *)dlsym(RTLD_DEFAULT, "UIWindowLevelAlert");
    return (alert ? *alert : 2000) + 1;
}

/// VoiceOver reads the screen as it shows, from its first element when
/// FOCUS is nil.
static void CartouchePauseAnnounce(id focus) {
    void (*post)(uint32_t, id) = (void (*)(uint32_t, id))dlsym(RTLD_DEFAULT, "UIAccessibilityPostNotification");
    uint32_t *screenChanged = (uint32_t *)dlsym(RTLD_DEFAULT, "UIAccessibilityScreenChangedNotification");
    if (post && screenChanged) post(*screenChanged, focus);
}

static void CartouchePauseShowScreen(void) {
    if (!pauseWindow) {
        Class windowClass = NSClassFromString(@"UIWindow");
        Class controllerClass = CartouchePauseControllerClass();
        id view = CartoucheControllerPauseView(gameName, messageText, resumeText, ^{
            CartoucheControllerPauseResume();
        });
        if (!windowClass || !controllerClass || !view) return;
        id<CartouchePauseUIKit> controller = [[controllerClass alloc] init];
        [controller setView:view];
        id<CartouchePauseUIKit> window = [[windowClass alloc] initWithWindowScene:gameScene];
        [window setWindowLevel:CartouchePauseWindowLevel()];
        [window setRootViewController:controller];
        pauseWindow = window;
    }
    // Not the key window: the game's stays it, with its first responder.
    [(id<CartouchePauseUIKit>)pauseWindow setHidden:NO];
    id controller = [(id<CartouchePauseUIKit>)pauseWindow rootViewController];
    [(id<CartouchePauseUIKit>)controller setNeedsStatusBarAppearanceUpdate];
    if ([controller respondsToSelector:@selector(setNeedsUpdateOfSupportedInterfaceOrientations)]) {
        [(id<CartouchePauseUIKit>)controller setNeedsUpdateOfSupportedInterfaceOrientations];
    }
    CartouchePauseAnnounce(nil);
}

static void CartouchePauseHideScreen(void) {
    [(id<CartouchePauseUIKit>)pauseWindow setHidden:YES];
}

// MARK: The record

/// The pauses recorded in the game's data folder, the last one first
/// changed by CHANGE: Cartouche reads them as it opens again
/// (CartoucheControllerPauseInPlace.record). The newest 50 stay.
static void CartouchePauseRecord(void (^change)(NSMutableArray<NSMutableDictionary *> *pauses)) {
    NSString *path = recordPath;
    if (!path) return;
    NSArray *saved = [NSArray arrayWithContentsOfFile:path];
    NSMutableArray<NSMutableDictionary *> *pauses = [NSMutableArray array];
    for (id pause in [saved isKindOfClass:NSArray.class] ? saved : @[]) {
        if ([pause isKindOfClass:NSDictionary.class]) [pauses addObject:[pause mutableCopy]];
    }
    change(pauses);
    while (pauses.count > 50) [pauses removeObjectAtIndex:0];
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:pauses format:NSPropertyListBinaryFormat_v1_0
                                                             options:0 error:nil];
    [NSFileManager.defaultManager createDirectoryAtPath:path.stringByDeletingLastPathComponent
                            withIntermediateDirectories:YES attributes:nil error:nil];
    NSError *error = nil;
    if (!data || ![data writeToFile:path options:NSDataWritingAtomic error:&error]) {
        NSLog(@"[Cartouche] the record of the pause for the controller could not be written: %@", error);
    }
}

/// How long the pause has lasted, to the record: the last of its pauses,
/// which has no ending yet. ENDING ends it.
static void CartouchePauseRecordLast(NSString *ending) {
    NSDate *paused = pausedAt;
    if (!paused) return;
    NSTimeInterval seconds = MAX(0, -paused.timeIntervalSinceNow);
    CartouchePauseRecord(^(NSMutableArray<NSMutableDictionary *> *pauses) {
        NSMutableDictionary *last = pauses.lastObject;
        if (!last || ![last[@"paused"] isEqual:paused]) {
            last = [@{@"paused": paused} mutableCopy];
            [pauses addObject:last];
        }
        last[@"seconds"] = @(seconds);
        if (ending) last[@"ending"] = ending;
    });
}

static void CartouchePauseStopRecordTimer(void) {
    if (recordTimer) dispatch_source_cancel(recordTimer);
    recordTimer = nil;
}

// MARK: The rule

static void CartouchePauseLookAgain(uint64_t generation);

/// Looks again once the delay has passed since the controller went.
static void CartouchePauseLook(void) {
    uint64_t generation = ++lookGeneration;
    double gone = (double)(CartouchePauseNow() - lostSince) / NSEC_PER_SEC;
    double left = MAX(0.05, CartoucheControllerPauseDelay - gone);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(left * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CartouchePauseLookAgain(generation);
    });
}

static void CartouchePausePause(void) {
    pausedAt = [NSDate date];
    held = YES;
    CartouchePauseTell(1);
    CartouchePauseShowScreen();
    NSLog(@"[Cartouche] no controller for 3 seconds: the game paused in Cartouche's place, Cartouche's screen over it, until a controller connects or Resume");
    CartouchePauseRecordLast(nil);
    recordTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(recordTimer, dispatch_time(DISPATCH_TIME_NOW, 15 * NSEC_PER_SEC), 15 * NSEC_PER_SEC, NSEC_PER_SEC);
    dispatch_source_set_event_handler(recordTimer, ^{
        CartouchePauseRecordLast(nil);
    });
    dispatch_resume(recordTimer);
}

/// The pause ends, as ENDING says: "controller", a controller connected,
/// or "resume", the player touched Resume. The game comes back to where
/// iOS says its scene is.
static void CartouchePauseEndPause(NSString *ending) {
    if (!pausedAt) return;
    CartouchePauseStopRecordTimer();
    CartouchePauseRecordLast(ending);
    NSTimeInterval seconds = MAX(0, -pausedAt.timeIntervalSinceNow);
    pausedAt = nil;
    held = NO;
    lostSince = 0;
    lookGeneration++;
    CartouchePauseHideScreen();
    CartouchePauseTell(CartouchePauseSceneLevel());
    NSLog(@"[Cartouche] the game comes back after %.0f seconds paused for its controller: %@", seconds,
          [ending isEqualToString:@"controller"] ? @"a controller connected" : @"Resume, on the screen");
}

static void CartouchePauseLookAgain(uint64_t generation) {
    if (generation != lookGeneration || !following || pausedAt || !inFrontNow || controllerCount > 0
        || !hadController || !lostSince) return;
    double gone = (double)(CartouchePauseNow() - lostSince) / NSEC_PER_SEC;
    // A timer may fire a few milliseconds early.
    if (gone < CartoucheControllerPauseDelay - 0.05) {
        CartouchePauseLook();
        return;
    }
    lostSince = 0;
    CartouchePausePause();
}

BOOL CartoucheControllerPauseFollow(id scene, id delegate, NSString *home, NSUInteger controllers) {
    CartoucheControllerPauseEnd();
    NSDictionary *plist = [NSDictionary dictionaryWithContentsOfFile:[home stringByAppendingPathComponent:CartoucheControllerPauseFile]];
    if (![plist isKindOfClass:NSDictionary.class]) plist = nil;
    // On unless the player turned it off, as behind the console.
    id pauses = plist[@"pauses"];
    if ([pauses isKindOfClass:NSNumber.class] && ![pauses boolValue]) return NO;
    NSString *(^text)(NSString *, NSString *) = ^NSString *(NSString *key, NSString *english) {
        id value = plist[key];
        return [value isKindOfClass:NSString.class] && [value length] ? value : english;
    };
    // The screen, and its window, before anything is followed: a game
    // paused with nothing to say so would look frozen.
    if (!scene || !delegate || !NSClassFromString(@"UIWindow") || !CartouchePauseControllerClass()
        || !CartoucheControllerPauseView(nil, @"", @"", ^{}) || !CartouchePauseHook(delegate)) {
        return NO;
    }
    gameScene = scene;
    gameDelegate = delegate;
    id game = plist[@"game"];
    gameName = [game isKindOfClass:NSString.class] ? game : nil;
    messageText = text(@"message", @"Paused: the controller disconnected. Connect it again to play on.");
    resumeText = text(@"resume", @"Resume");
    recordPath = [home stringByAppendingPathComponent:CartoucheControllerPauseRecordFile];
    told = CartouchePauseSceneLevel();
    inFrontNow = told == 3;
    controllerCount = controllers;
    hadController = controllers > 0;
    following = YES;
    return YES;
}

void CartoucheControllerPauseControllersChanged(NSUInteger controllers) {
    controllerCount = controllers;
    if (!following) return;
    if (pausedAt) {
        if (controllers > 0) {
            hadController = YES;
            CartouchePauseEndPause(@"controller");
        }
        return;
    }
    if (controllers > 0) {
        hadController = YES;
        lostSince = 0;
        lookGeneration++;
        return;
    }
    if (!inFrontNow || !hadController || lostSince) return;
    lostSince = CartouchePauseNow();
    CartouchePauseLook();
}

void CartoucheControllerPauseInFront(BOOL inFront) {
    if (!following || inFront == inFrontNow) return;
    inFrontNow = inFront;
    lostSince = 0;
    lookGeneration++;
    if (!inFront || pausedAt) return;
    // Back in front without the controller it had: from now on, as iOS
    // gives the game back to the player at once.
    if (controllerCount > 0) {
        hadController = YES;
    } else if (hadController) {
        lostSince = CartouchePauseNow();
        CartouchePauseLook();
    }
}

void CartoucheControllerPauseResume(void) {
    if (!following || !pausedAt) return;
    // Played on the screen from now on, until a controller connects.
    hadController = controllerCount > 0;
    CartouchePauseEndPause(@"resume");
}

BOOL CartoucheControllerPauseIsPaused(void) {
    return pausedAt != nil;
}

id CartoucheControllerPauseWindow(void) {
    return pauseWindow && ![(id<CartouchePauseUIKit>)pauseWindow isHidden] ? pauseWindow : nil;
}

void CartoucheControllerPauseEnd(void) {
    if (pausedAt) {
        CartouchePauseStopRecordTimer();
        pausedAt = nil;
        held = NO;
        CartouchePauseTell(CartouchePauseSceneLevel());
    }
    if (pauseWindow) {
        CartouchePauseHideScreen();
        [(id<CartouchePauseUIKit>)pauseWindow setRootViewController:nil];
    }
    pauseWindow = nil;
    following = NO;
    lostSince = 0;
    lookGeneration++;
    hadController = NO;
    controllerCount = 0;
    inFrontNow = NO;
    gameScene = nil;
    gameDelegate = nil;
    recordPath = nil;
}
