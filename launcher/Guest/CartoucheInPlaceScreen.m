//
//  CartoucheInPlaceScreen.m
//  Cartouche
//
//  A game started in Cartouche's place is Cartouche's own process, and
//  nothing of its console runs while the game plays: what the console does
//  over a game behind it, Cartouche's code inside the game does there. This
//  is what it pauses the game with, and shows over it: as its last
//  controller disconnects (CartoucheControllerPauseScreen.m,
//  docs/decisions/207.md), and as the player asks for Cartouche with its
//  Home button (CartoucheInPlaceHome.m, docs/decisions/247.md).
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
//  picture, a symbol, the game's name, why it paused and what the player
//  can do. It turns as the game's own screen turns, keeps the status bar
//  hidden as the game does, and is VoiceOver's alone while it shows.
//
//  Each pause goes in a record in the game's data folder, as it begins,
//  every 15 seconds and as it ends, which Cartouche reads as it opens again
//  after the game, for its journal and the measurements
//  (CartoucheTelemetry.notePausesInPlace).
//
//  app/scripts/prepare.sh copies this folder into LiveContainer's Tweaks
//  folder, which builds into LiveContainerShared, loaded in every
//  LiveContainer process before UIKit: this file finds UIKit's classes and
//  names at run time (CartoucheInPlaceUIKit.h). CartoucheGameInPlace.m
//  starts it in a game in Cartouche's place. It needs neither LiveContainer
//  nor a game, so that the launcher's harness runs it in a scene of its
//  own, with a scene delegate of its own (launcher/Harness/Tests/
//  InPlacePauseTests.swift, InPlaceHomeTests.swift), and its gallery shows
//  the screens.
//

@import Foundation;
#include <dlfcn.h>
#include <objc/runtime.h>
#import "CartoucheInPlaceScreen.h"
#import "CartoucheInPlaceUIKit.h"

// MARK: UIKit's names

/// Each looked for once: dlsym goes through all that the process has
/// loaded, which held the main thread for 6.84 s in the harness, on a busy
/// Mac of the CI's, for a name the tests before had found already (17
/// December 2026).
void *CartoucheUIKitSymbol(const char *symbol) {
    static NSMutableDictionary<NSString *, NSValue *> *found;
    if (!found) found = [NSMutableDictionary dictionary];
    NSString *name = @(symbol);
    NSValue *known = found[name];
    if (!known) {
        void *place = dlsym(RTLD_DEFAULT, symbol);
        // Its library may load later: looked for again then.
        if (!place) return NULL;
        known = [NSValue valueWithPointer:place];
        found[name] = known;
    }
    return known.pointerValue;
}

@implementation CartoucheInPlaceChoice

+ (instancetype)choiceWithTitle:(NSString *)title action:(void (^)(void))action {
    CartoucheInPlaceChoice *choice = [[self alloc] init];
    if (choice) {
        choice->_title = [title copy];
        choice->_action = [action copy];
    }
    return choice;
}

@end

// MARK: The screen's content

/// Cartouche's colours (CartoucheTheme.swift): its stage, its indigo and
/// its pink.
static id CartoucheInPlaceStage(void) {
    return [CartoucheUIKitClass(@"UIColor") colorWithRed:0.035 green:0.039 blue:0.067 alpha:0.86];
}

static id CartoucheInPlaceIndigo(void) {
    return [CartoucheUIKitClass(@"UIColor") colorWithRed:0.310 green:0.275 blue:0.898 alpha:1];
}

static id CartoucheInPlacePink(void) {
    return [CartoucheUIKitClass(@"UIColor") colorWithRed:0.925 green:0.282 blue:0.600 alpha:1];
}

static id CartoucheInPlaceWhite(double alpha) {
    return [CartoucheUIKitClass(@"UIColor") colorWithWhite:1 alpha:alpha];
}

/// What a screen's view keeps: its choices and their buttons, one of which
/// is filled, the one a controller takes, and what gives way once the
/// player has chosen to leave.
@interface CartoucheInPlaceContent : NSObject
@property (nonatomic, copy) NSArray<CartoucheInPlaceChoice *> *choices;
@property (nonatomic, copy) NSArray *buttons;
@property (nonatomic) NSUInteger filled;
@property (nonatomic, strong) id message;
@property (nonatomic, strong) id stack;
/// The buttons' row, or the only button.
@property (nonatomic, strong) id row;
/// The buttons are one above the other, rather than side by side.
@property (nonatomic) BOOL narrow;
@property (nonatomic) BOOL waits;
/// The spinner, once the screen has waited.
@property (nonatomic, strong) id spinner;
- (void)touched:(id)button;
- (void)fill:(NSUInteger)index;
- (void)fitWidth:(double)width;
@end

@implementation CartoucheInPlaceContent

- (void)touched:(id)button {
    NSUInteger index = [self.buttons indexOfObjectIdenticalTo:button];
    if (index == NSNotFound || self.waits) return;
    self.choices[index].action();
}

/// The button at INDEX in Cartouche's indigo, the others in a grey the
/// stage shows through.
- (void)fill:(NSUInteger)index {
    self.filled = index;
    [self.buttons enumerateObjectsUsingBlock:^(id<CartoucheUIKit> button, NSUInteger position, BOOL *stop) {
        id<CartoucheUIKit> configuration = [button configuration];
        [configuration setBaseBackgroundColor:position == index ? CartoucheInPlaceIndigo() : CartoucheInPlaceWhite(0.18)];
        [button setConfiguration:configuration];
    }];
}

/// Side by side over a game held sideways, where the screen is low; one
/// above the other over one held upright, where it is narrow: 440 points at
/// most on an iPhone, where one held sideways has 568 at least.
- (void)fitWidth:(double)width {
    BOOL narrow = width < 480;
    if (self.buttons.count < 2 || narrow == self.narrow) return;
    self.narrow = narrow;
    [(id<CartoucheUIKit>)self.row setAxis:narrow ? CartoucheUIKitVertical : CartoucheUIKitHorizontal];
}

@end

static char CartoucheInPlaceContentKey;

static CartoucheInPlaceContent *CartoucheInPlaceContentOf(id view) {
    return view ? objc_getAssociatedObject(view, &CartoucheInPlaceContentKey) : nil;
}

/// A label of the screen: TEXT in the text style STYLE, BOLD or not, in
/// COLOR, centred, on as many lines as it takes, and as large as the player
/// set the text.
static id CartoucheInPlaceLabel(NSString *text, NSString *style, BOOL bold, id color) {
    Class<CartoucheUIKitClasses> fontClass = CartoucheUIKitClass(@"UIFont");
    id<CartoucheUIKit> label = [[NSClassFromString(@"UILabel") alloc] init];
    id font = [fontClass preferredFontForTextStyle:style];
    if (bold) {
        id descriptor = [[(id<CartoucheUIKit>)font fontDescriptor] fontDescriptorWithSymbolicTraits:CartoucheUIKitFontBold];
        if (descriptor) font = [fontClass fontWithDescriptor:descriptor size:0];
    }
    [label setText:text];
    [label setFont:font];
    [label setAdjustsFontForContentSizeCategory:YES];
    [label setTextColor:color];
    [label setTextAlignment:CartoucheUIKitTextCentered];
    [label setNumberOfLines:0];
    [label setTranslatesAutoresizingMaskIntoConstraints:NO];
    return label;
}

/// A button of the screen, a large capsule: TITLE, whose touch calls
/// TARGET.
static id CartoucheInPlaceButton(NSString *title, id target) {
    id<CartoucheUIKit> configuration = [CartoucheUIKitClass(@"UIButtonConfiguration") filledButtonConfiguration];
    [configuration setTitle:title];
    [configuration setBaseBackgroundColor:CartoucheInPlaceIndigo()];
    [configuration setBaseForegroundColor:CartoucheInPlaceWhite(1)];
    [configuration setCornerStyle:CartoucheUIKitCapsule];
    [configuration setButtonSize:CartoucheUIKitLarge];
    // On several lines, in the largest text sizes.
    [configuration setTitleAlignment:CartoucheUIKitTitleCentered];
    id<CartoucheUIKit> button = [CartoucheUIKitClass(@"UIButton") buttonWithConfiguration:configuration primaryAction:nil];
    [button addTarget:target action:@selector(touched:) forControlEvents:CartoucheUIKitPrimaryAction];
    [button setTranslatesAutoresizingMaskIntoConstraints:NO];
    return button;
}

id CartoucheInPlaceView(NSString *symbol, NSString *game, NSString *message, NSArray<CartoucheInPlaceChoice *> *choices) {
    Class viewClass = NSClassFromString(@"UIView");
    Class stackClass = NSClassFromString(@"UIStackView");
    Class imageViewClass = NSClassFromString(@"UIImageView");
    Class<CartoucheUIKitClasses> imageClass = CartoucheUIKitClass(@"UIImage");
    Class<CartoucheUIKitClasses> symbolClass = CartoucheUIKitClass(@"UIImageSymbolConfiguration");
    NSString *titleStyle = CartoucheUIKitName("UIFontTextStyleTitle2");
    NSString *bodyStyle = CartoucheUIKitName("UIFontTextStyleBody");
    if (!viewClass || !stackClass || !imageViewClass || !imageClass || !symbolClass || !titleStyle || !bodyStyle) return nil;
    for (NSString *name in @[@"UIColor", @"UIFont", @"UILabel", @"UIButton", @"UIButtonConfiguration",
                             @"UIActivityIndicatorView", @"NSLayoutConstraint"]) {
        if (!NSClassFromString(name)) return nil;
    }

    // Cartouche's stage, dimmed over the game's last picture.
    id<CartoucheUIKit> root = [[viewClass alloc] init];
    [root setBackgroundColor:CartoucheInPlaceStage()];
    [root setAccessibilityViewIsModal:YES];

    id image = [imageClass systemImageNamed:symbol withConfiguration:[symbolClass configurationWithPointSize:44]];
    id<CartoucheUIKit> icon = [[imageViewClass alloc] initWithImage:image];
    [icon setTintColor:CartoucheInPlacePink()];
    [icon setTranslatesAutoresizingMaskIntoConstraints:NO];

    NSMutableArray *views = [NSMutableArray arrayWithObject:icon];
    id title = game.length ? CartoucheInPlaceLabel(game, titleStyle, YES, CartoucheInPlaceWhite(1)) : nil;
    if (title) [views addObject:title];
    id text = CartoucheInPlaceLabel(message, bodyStyle, NO, CartoucheInPlaceWhite(0.68));
    [views addObject:text];

    CartoucheInPlaceContent *content = [[CartoucheInPlaceContent alloc] init];
    // The view keeps what its buttons call.
    objc_setAssociatedObject(root, &CartoucheInPlaceContentKey, content, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSMutableArray *buttons = [NSMutableArray array];
    for (CartoucheInPlaceChoice *choice in choices) [buttons addObject:CartoucheInPlaceButton(choice.title, content)];
    content.choices = choices;
    content.buttons = buttons;
    content.message = text;
    if (buttons.count > 1) {
        // Side by side, until the view has its width (fitWidth:), and each
        // as large as the other.
        id<CartoucheUIKit> row = [[stackClass alloc] initWithArrangedSubviews:buttons];
        [row setAxis:CartoucheUIKitHorizontal];
        [row setDistribution:CartoucheUIKitStackFillEqually];
        [row setSpacing:12];
        [row setTranslatesAutoresizingMaskIntoConstraints:NO];
        content.row = row;
        [content fill:0];
    } else {
        content.row = buttons.firstObject;
    }
    if (content.row) [views addObject:content.row];

    id<CartoucheUIKit> stack = [[stackClass alloc] initWithArrangedSubviews:views];
    [stack setAxis:CartoucheUIKitVertical];
    [stack setAlignment:CartoucheUIKitStackCentered];
    [stack setSpacing:12];
    [stack setCustomSpacing:18 afterView:icon];
    [stack setCustomSpacing:28 afterView:text];
    [stack setTranslatesAutoresizingMaskIntoConstraints:NO];
    content.stack = stack;
    [root addSubview:stack];

    const double widest = 440;
    id<CartoucheUIKit> safe = [root safeAreaLayoutGuide];
    NSMutableArray *constraints = [NSMutableArray arrayWithArray:@[
        [[stack centerXAnchor] constraintEqualToAnchor:[root centerXAnchor]],
        [[stack centerYAnchor] constraintEqualToAnchor:[safe centerYAnchor]],
        [[stack widthAnchor] constraintLessThanOrEqualToConstant:widest],
        [[stack leadingAnchor] constraintGreaterThanOrEqualToAnchor:[safe leadingAnchor] constant:24],
        [[stack trailingAnchor] constraintLessThanOrEqualToAnchor:[safe trailingAnchor] constant:-24],
        [[stack topAnchor] constraintGreaterThanOrEqualToAnchor:[safe topAnchor] constant:16],
        [[stack bottomAnchor] constraintLessThanOrEqualToAnchor:[safe bottomAnchor] constant:-16],
    ]];
    for (id<CartoucheUIKit> view in views) {
        if (view != icon) [constraints addObject:[[view widthAnchor] constraintLessThanOrEqualToAnchor:[stack widthAnchor]]];
    }
    if (buttons.count > 1) {
        // The screen says how wide the buttons are, not their titles: a
        // title goes on another line sooner than it asks for room, and its
        // button then stays as narrow as its longest word.
        id<CartoucheUIKit> wide = [[stack widthAnchor] constraintEqualToConstant:widest];
        [wide setPriority:CartoucheUIKitPriorityHigh];
        [constraints addObject:wide];
        [constraints addObject:[[(id<CartoucheUIKit>)content.row widthAnchor] constraintEqualToAnchor:[stack widthAnchor]]];
    }
    [CartoucheUIKitClass(@"NSLayoutConstraint") activateConstraints:constraints];
    return root;
}

void CartoucheInPlaceViewMove(id view, CartoucheInPlaceMove move) {
    CartoucheInPlaceContent *content = CartoucheInPlaceContentOf(view);
    if (!content.choices.count || content.waits) return;
    switch (move) {
        case CartoucheInPlaceMovePrevious:
            if (content.filled > 0) [content fill:content.filled - 1];
            break;
        case CartoucheInPlaceMoveNext:
            if (content.filled + 1 < content.choices.count) [content fill:content.filled + 1];
            break;
        case CartoucheInPlaceMoveTake:
            content.choices[content.filled].action();
            break;
    }
}

void CartoucheInPlaceViewFit(id view, double width) {
    [CartoucheInPlaceContentOf(view) fitWidth:width];
}

void CartoucheInPlaceViewWait(id view, NSString *message) {
    CartoucheInPlaceContent *content = CartoucheInPlaceContentOf(view);
    if (!content) return;
    content.waits = YES;
    [(id<CartoucheUIKit>)content.message setText:message];
    [(id<CartoucheUIKit>)content.row setHidden:YES];
    if (content.spinner) return;
    id<CartoucheUIKit> spinner = [[NSClassFromString(@"UIActivityIndicatorView") alloc]
        initWithActivityIndicatorStyle:CartoucheUIKitSpinner];
    [spinner setColor:CartoucheInPlaceWhite(1)];
    [spinner startAnimating];
    content.spinner = spinner;
    // Where the choices were.
    [(id<CartoucheUIKit>)content.stack addArrangedSubview:spinner];
}

void CartoucheInPlaceViewOffer(id view, CartoucheInPlaceChoice *choice) {
    CartoucheInPlaceContent *content = CartoucheInPlaceContentOf(view);
    if (!content.waits) return;
    id button = CartoucheInPlaceButton(choice.title, content);
    content.choices = @[choice];
    content.buttons = @[button];
    content.filled = 0;
    content.row = button;
    content.waits = NO;
    [(id<CartoucheUIKit>)content.stack addArrangedSubview:button];
    // As wide as the choices were, for the same reason as theirs
    // (CartoucheInPlaceView).
    [CartoucheUIKitClass(@"NSLayoutConstraint") activateConstraints:@[
        [[(id<CartoucheUIKit>)button widthAnchor] constraintEqualToAnchor:[(id<CartoucheUIKit>)content.stack widthAnchor]],
    ]];
}

// MARK: The game's scene delegate

typedef void (*CartoucheInPlaceCall)(id, SEL, id);

// The game followed.
static id gameScene;
static id gameDelegate;
// The game's scene delegate's calls, through this file's.
static Class hookedClass;
static CartoucheInPlaceCall resignActive;
static CartoucheInPlaceCall enterBackground;
static CartoucheInPlaceCall enterForeground;
static CartoucheInPlaceCall becomeActive;
/// While the game is paused, nxnative's scene stays in the background,
/// whatever iOS says.
static BOOL held;
/// What the game's scene delegate last heard: 3 active, 2 in front but not
/// active, 1 in the background.
static int told;
static id screenWindow;

static void CartoucheInPlaceResignActive(id self, SEL _cmd, id scene) {
    if (scene == gameScene) {
        if (held) return;
        told = 2;
    }
    if (resignActive) resignActive(self, _cmd, scene);
}

static void CartoucheInPlaceEnterBackground(id self, SEL _cmd, id scene) {
    if (scene == gameScene) {
        if (held) return;
        told = 1;
    }
    if (enterBackground) enterBackground(self, _cmd, scene);
}

static void CartoucheInPlaceEnterForeground(id self, SEL _cmd, id scene) {
    if (scene == gameScene) {
        if (held) return;
        told = 2;
    }
    if (enterForeground) enterForeground(self, _cmd, scene);
}

static void CartoucheInPlaceBecomeActive(id self, SEL _cmd, id scene) {
    if (scene == gameScene) {
        if (held) return;
        told = 3;
    }
    if (becomeActive) becomeActive(self, _cmd, scene);
}

/// The scene delegate's calls of DELEGATE's class through this file's,
/// once: those it has. NO for another class than the one before.
static BOOL CartoucheInPlaceHook(id delegate) {
    Class delegateClass = object_getClass(delegate);
    if (hookedClass) return hookedClass == delegateClass;
    struct { SEL selector; IMP replacement; CartoucheInPlaceCall *original; } calls[] = {
        {@selector(sceneWillResignActive:), (IMP)CartoucheInPlaceResignActive, &resignActive},
        {@selector(sceneDidEnterBackground:), (IMP)CartoucheInPlaceEnterBackground, &enterBackground},
        {@selector(sceneWillEnterForeground:), (IMP)CartoucheInPlaceEnterForeground, &enterForeground},
        {@selector(sceneDidBecomeActive:), (IMP)CartoucheInPlaceBecomeActive, &becomeActive},
    };
    for (size_t index = 0; index < sizeof(calls) / sizeof(calls[0]); index++) {
        Method method = class_getInstanceMethod(delegateClass, calls[index].selector);
        if (method) *calls[index].original = (CartoucheInPlaceCall)method_setImplementation(method, calls[index].replacement);
    }
    hookedClass = delegateClass;
    return YES;
}

/// What iOS says of the game's scene now: 3 active, 2 in front but not
/// active, 1 in the background or not attached.
static int CartoucheInPlaceSceneLevel(void) {
    if (!gameScene) return 1;
    NSInteger state = [(id<CartoucheUIKit>)gameScene activationState];
    return state == CartoucheUIKitSceneActive ? 3 : state == CartoucheUIKitSceneInactive ? 2 : 1;
}

/// Tells the game's scene delegate, step by step, as iOS would, that its
/// scene is at LEVEL.
static void CartoucheInPlaceTell(int level) {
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

// MARK: The screen's window

/// -[CartoucheInPlaceViewController supportedInterfaceOrientations]: the
/// game's own, so that the screen turns as the game does.
static NSUInteger CartoucheInPlaceOrientations(id self, SEL _cmd) {
    id root = [(id<CartoucheUIKit>)CartoucheInPlaceGameWindow() rootViewController];
    return root ? [(id<CartoucheUIKit>)root supportedInterfaceOrientations] : CartoucheUIKitAllButUpsideDown;
}

/// -[CartoucheInPlaceViewController viewWillLayoutSubviews], where UIKit's
/// own does nothing: the screen fits its width, which changes as the game
/// turns.
static void CartoucheInPlaceWillLayOut(id self, SEL _cmd) {
    id<CartoucheUIKit> view = [(id<CartoucheUIKit>)self view];
    CartoucheInPlaceViewFit(view, [view bounds].width);
}

static BOOL CartoucheInPlaceYes(id self, SEL _cmd) {
    return YES;
}

static BOOL CartoucheInPlaceNo(id self, SEL _cmd) {
    return NO;
}

/// The screen's view controller, a UIViewController of UIKit's made here at
/// run time.
static Class CartoucheInPlaceControllerClass(void) {
    static Class controllerClass;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Class base = NSClassFromString(@"UIViewController");
        if (!base) return;
        Class made = objc_allocateClassPair(base, "CartoucheInPlaceViewController", 0);
        if (!made) {
            controllerClass = NSClassFromString(@"CartoucheInPlaceViewController");
            return;
        }
        char orientations[8], yes[8];
        snprintf(orientations, sizeof(orientations), "%s@:", @encode(NSUInteger));
        snprintf(yes, sizeof(yes), "%s@:", @encode(BOOL));
        class_addMethod(made, NSSelectorFromString(@"supportedInterfaceOrientations"), (IMP)CartoucheInPlaceOrientations, orientations);
        class_addMethod(made, NSSelectorFromString(@"viewWillLayoutSubviews"), (IMP)CartoucheInPlaceWillLayOut, "v@:");
        class_addMethod(made, NSSelectorFromString(@"prefersStatusBarHidden"), (IMP)CartoucheInPlaceYes, yes);
        class_addMethod(made, NSSelectorFromString(@"prefersHomeIndicatorAutoHidden"), (IMP)CartoucheInPlaceNo, yes);
        objc_registerClassPair(made);
        controllerClass = made;
    });
    return controllerClass;
}

/// The level of the screen's window: over nxnative's windows and its
/// alerts.
static double CartoucheInPlaceWindowLevel(void) {
    double *alert = (double *)CartoucheUIKitSymbol("UIWindowLevelAlert");
    return (alert ? *alert : 2000) + 1;
}

/// VoiceOver reads the screen as it shows, from its first element.
static void CartoucheInPlaceAnnounce(void) {
    void (*post)(uint32_t, id) = (void (*)(uint32_t, id))CartoucheUIKitSymbol("UIAccessibilityPostNotification");
    uint32_t *screenChanged = (uint32_t *)CartoucheUIKitSymbol("UIAccessibilityScreenChangedNotification");
    if (post && screenChanged) post(*screenChanged, nil);
}

static void CartoucheInPlaceShowScreen(id view) {
    id<CartoucheUIKit> controller = [[CartoucheInPlaceControllerClass() alloc] init];
    [controller setView:view];
    if (!screenWindow) {
        id<CartoucheUIKit> window = [[NSClassFromString(@"UIWindow") alloc] initWithWindowScene:gameScene];
        [window setWindowLevel:CartoucheInPlaceWindowLevel()];
        screenWindow = window;
    }
    [(id<CartoucheUIKit>)screenWindow setRootViewController:controller];
    // Not the key window: the game's stays it, with its first responder.
    [(id<CartoucheUIKit>)screenWindow setHidden:NO];
    [controller setNeedsStatusBarAppearanceUpdate];
    if ([(id)controller respondsToSelector:@selector(setNeedsUpdateOfSupportedInterfaceOrientations)]) {
        [controller setNeedsUpdateOfSupportedInterfaceOrientations];
    }
    CartoucheInPlaceAnnounce();
}

static void CartoucheInPlaceHideScreen(void) {
    [(id<CartoucheUIKit>)screenWindow setHidden:YES];
    [(id<CartoucheUIKit>)screenWindow setRootViewController:nil];
}

// MARK: The record

/// When the game paused, while it stays paused.
static NSDate *pausedAt;
/// The record the pause goes in, and what it says of it besides.
static NSString *recordPath;
static NSDictionary<NSString *, id> *recordFields;
static dispatch_source_t recordTimer;

/// How long the pause has lasted, to the record: the last of its pauses,
/// which has no ending yet. ENDING ends it. The newest 50 stay.
static void CartoucheInPlaceRecord(NSString *ending) {
    NSDate *paused = pausedAt;
    NSString *path = recordPath;
    if (!paused || !path) return;
    NSArray *saved = [NSArray arrayWithContentsOfFile:path];
    NSMutableArray<NSMutableDictionary *> *pauses = [NSMutableArray array];
    for (id pause in [saved isKindOfClass:NSArray.class] ? saved : @[]) {
        if ([pause isKindOfClass:NSDictionary.class]) [pauses addObject:[pause mutableCopy]];
    }
    NSMutableDictionary *last = pauses.lastObject;
    if (!last || ![last[@"paused"] isEqual:paused]) {
        last = [@{@"paused": paused} mutableCopy];
        [last addEntriesFromDictionary:recordFields ?: @{}];
        [pauses addObject:last];
    }
    last[@"seconds"] = @(MAX(0, -paused.timeIntervalSinceNow));
    if (ending) last[@"ending"] = ending;
    while (pauses.count > 50) [pauses removeObjectAtIndex:0];
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:pauses format:NSPropertyListBinaryFormat_v1_0
                                                             options:0 error:nil];
    [NSFileManager.defaultManager createDirectoryAtPath:path.stringByDeletingLastPathComponent
                            withIntermediateDirectories:YES attributes:nil error:nil];
    NSError *error = nil;
    if (!data || ![data writeToFile:path options:NSDataWritingAtomic error:&error]) {
        NSLog(@"[Cartouche] the record of the game's pause could not be written: %@", error);
    }
}

static void CartoucheInPlaceStopRecordTimer(void) {
    if (recordTimer) dispatch_source_cancel(recordTimer);
    recordTimer = nil;
}

// MARK: The pause

BOOL CartoucheInPlaceFollow(id scene, id delegate) {
    if (scene && scene == gameScene && delegate == gameDelegate) return YES;
    // The screen, and its window, before anything is followed: a game
    // paused with nothing to say so would look frozen.
    if (!scene || !delegate || !NSClassFromString(@"UIWindow") || !CartoucheInPlaceControllerClass()
        || !CartoucheInPlaceView(@"pause.fill", nil, @"", @[]) || !CartoucheInPlaceHook(delegate)) {
        return NO;
    }
    CartoucheInPlaceEnd();
    gameScene = scene;
    gameDelegate = delegate;
    told = CartoucheInPlaceSceneLevel();
    return YES;
}

BOOL CartoucheInPlaceIsInFront(void) {
    return CartoucheInPlaceSceneLevel() == 3;
}

id CartoucheInPlaceGameWindow(void) {
    for (id window in [(id<CartoucheUIKit>)gameScene windows]) {
        if (window != screenWindow && [(id<CartoucheUIKit>)window rootViewController]) return window;
    }
    return nil;
}

BOOL CartoucheInPlacePause(id view, NSString *record, NSDictionary<NSString *, id> *fields) {
    if (!gameScene || !view || pausedAt) return NO;
    pausedAt = [NSDate date];
    recordPath = [record copy];
    recordFields = [fields copy];
    held = YES;
    CartoucheInPlaceTell(1);
    CartoucheInPlaceShowScreen(view);
    CartoucheInPlaceRecord(nil);
    recordTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(recordTimer, dispatch_time(DISPATCH_TIME_NOW, 15 * NSEC_PER_SEC), 15 * NSEC_PER_SEC, NSEC_PER_SEC);
    dispatch_source_set_event_handler(recordTimer, ^{
        CartoucheInPlaceRecord(nil);
    });
    dispatch_resume(recordTimer);
    return YES;
}

NSTimeInterval CartoucheInPlaceComeBack(NSString *ending) {
    if (!pausedAt) return 0;
    CartoucheInPlaceStopRecordTimer();
    CartoucheInPlaceRecord(ending);
    NSTimeInterval seconds = MAX(0, -pausedAt.timeIntervalSinceNow);
    pausedAt = nil;
    held = NO;
    CartoucheInPlaceHideScreen();
    CartoucheInPlaceTell(CartoucheInPlaceSceneLevel());
    return seconds;
}

void CartoucheInPlaceRunUnderScreen(void) {
    if (!pausedAt) return;
    held = NO;
    CartoucheInPlaceTell(CartoucheInPlaceSceneLevel());
}

void CartoucheInPlaceEndGame(NSString *ending) {
    if (!pausedAt) return;
    CartoucheInPlaceStopRecordTimer();
    CartoucheInPlaceRecord(ending);
}

BOOL CartoucheInPlaceIsPaused(void) {
    return pausedAt != nil;
}

id CartoucheInPlaceWindow(void) {
    return screenWindow && ![(id<CartoucheUIKit>)screenWindow isHidden] ? screenWindow : nil;
}

void CartoucheInPlaceEnd(void) {
    if (pausedAt) {
        CartoucheInPlaceStopRecordTimer();
        pausedAt = nil;
        held = NO;
        CartoucheInPlaceTell(CartoucheInPlaceSceneLevel());
    }
    if (screenWindow) CartoucheInPlaceHideScreen();
    screenWindow = nil;
    recordPath = nil;
    recordFields = nil;
    gameScene = nil;
    gameDelegate = nil;
}
