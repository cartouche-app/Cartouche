//
//  CartoucheStretchedPictureView.m
//  Cartouche
//
//  Stretch the picture, a choice of the game's settings in Cartouche, off
//  until the player turns it on (docs/decisions/229.md): in landscape, the
//  game's picture fills the whole screen, stretched, instead of keeping its
//  shape between two black bands.
//
//  nxnative's iOS front end lays out its views at each change of the
//  screen (front_ios.m, DmRootVC viewDidLayoutSubviews): the game's view,
//  a view of Metal whose drawable nxnative presents the picture into, takes
//  the rectangle of the picture's shape that fits the screen (DmLayout.h,
//  dm_layout), and the gamepad's view the whole screen; then the gamepad is
//  given the layout (DmGamepad arrange:), from which it places the touch
//  controls and maps a finger on the game to the game's touch screen,
//  on the picture's rectangle. nxnative's present keeps the picture's shape
//  in the drawable, whatever its size: a larger view would only bring bands
//  of its own. Here, as the gamepad is given the layout, the game's view
//  keeps the picture's size, which its drawable keeps too, and Core
//  Animation stretches it to the screen, by the view's transform; and the
//  gamepad is given the whole screen as the picture's rectangle, so that a
//  finger on the game lands where the stretched picture shows it. The touch
//  controls stay where nxnative puts them, by the screen and its safe area.
//  nxnative itself is untouched.
//
//  Only where nxnative fits the picture over the controls in landscape,
//  leaving bands on two sides: not in portrait, nor on an iPhone Duo half
//  open, where the picture is above the controls; not for a picture the
//  player placed (Custom viewport); not where it fills the screen already.
//  On a TV, by cable or AirPlay, nxnative moves the game's view there, into
//  a view of its own that fits the picture to the TV: the picture keeps its
//  shape there, and the iPhone is all gamepad. The screen is the view's: an
//  iPad's window in Split View or Stage Manager as much as an iPhone's
//  screen.
//
//  CartoucheStretchedPicture.m reads the player's choice in the game's data
//  folder, which Cartouche writes as Play starts the game
//  (CartoucheStretchedPictureIsOn), and calls
//  CartoucheStretchedPictureStretch with nxnative's gamepad class.
//
//  app/scripts/prepare.sh copies this folder into LiveContainer's Tweaks
//  folder, which builds into LiveContainerShared, loaded in every
//  LiveContainer process before UIKit: like CartoucheControllerPauseScreen.m,
//  this file finds UIKit's and Core Animation's classes at run time, and
//  links neither UIKit nor QuartzCore nor CoreGraphics. It needs neither
//  LiveContainer nor a game, so that the launcher's harness runs it with
//  views of its own, laid out as nxnative lays its views out
//  (launcher/Harness/Tests/StretchedPictureTests.swift).
//

@import Foundation;
#include <math.h>
#include <objc/runtime.h>
#import "CartoucheStretchedPictureView.h"

NSString *const CartoucheStretchedPictureFile = @"Library/Cartouche/StretchedPicture.plist";
NSString *const CartoucheStretchedPictureKey = @"stretch";

// CoreGraphics' CGPoint, CGRect and CGAffineTransform, whose CGFloat is a
// double on every device iOS 15 runs on: the same in memory, and in the
// calls that take or give them.
typedef struct { double x, y; } CartoucheStretchPoint;
typedef struct { double x, y, width, height; } CartoucheStretchRect;
typedef struct { double a, b, c, d, tx, ty; } CartoucheStretchTransform;

// nxnative's DmLayout (DmLayout.h): since its 6e416dc7 (3 December 2026),
// with the flag of Custom viewport; before, from its e2fadf22 (4 November
// 2026), without it.
typedef struct {
    CartoucheStretchRect game, controls;
    BOOL separated, topSafeOnly, customPicture;
} CartoucheStretchLayout;
typedef struct {
    CartoucheStretchRect game, controls;
    BOOL separated, topSafeOnly;
} CartoucheStretchOlderLayout;

// The calls this file makes on UIKit's views, found at run time.
@protocol CartoucheStretchView
- (id)superview;
- (NSArray *)subviews;
- (id)layer;
- (CartoucheStretchRect)bounds;
- (void)setBounds:(CartoucheStretchRect)bounds;
- (CartoucheStretchRect)frame;
- (void)setFrame:(CartoucheStretchRect)frame;
- (void)setCenter:(CartoucheStretchPoint)center;
- (CartoucheStretchTransform)transform;
- (void)setTransform:(CartoucheStretchTransform)transform;
- (void)setNeedsLayout;
@end

static const CartoucheStretchTransform CartoucheStretchIdentity = { 1, 0, 0, 1, 0, 0 };
/// A point: nxnative rounds the picture's place down to whole points
/// (DmLayout.h, dm_aspect_fit).
static const double CartoucheStretchSlack = 1;

/// The gamepad classes stretched, the newer layout's and the older's, and
/// their calls as nxnative wrote them.
static Class stretched, stretchedOlder;
static void (*arrange)(id, SEL, CartoucheStretchLayout);
static void (*arrangeOlder)(id, SEL, CartoucheStretchOlderLayout);
/// The game's view, stretched or not, last found beside the gamepad: on a
/// TV, it is no longer there.
static __weak id<CartoucheStretchView> gameView;
/// What the game's log last heard of the picture.
static NSString *said;

BOOL CartoucheStretchedPictureIsOn(NSString *home) {
    NSDictionary *plist = [NSDictionary dictionaryWithContentsOfFile:[home stringByAppendingPathComponent:CartoucheStretchedPictureFile]];
    if (![plist isKindOfClass:NSDictionary.class]) return NO;
    id stretch = plist[CartoucheStretchedPictureKey];
    return [stretch isKindOfClass:NSNumber.class] && [stretch boolValue];
}

/// Whether the picture at PICTURE fills SCREEN stretched: in landscape,
/// over the controls rather than above them (SEPARATED), not PLACED by the
/// player (Custom viewport), and fitted to the screen by nxnative, as wide
/// as it with bands above and below, or as tall with bands beside it.
static BOOL CartoucheStretchedPictureFits(CartoucheStretchRect screen, CartoucheStretchRect picture, BOOL separated, BOOL placed) {
    if (separated || placed || !(screen.width > screen.height) || !(screen.height > 0)) return NO;
    if (!(picture.width > 0) || !(picture.height > 0)) return NO;
    // Inside the screen: nxnative's Fill, until its 82890e3a (2 December
    // 2026), cut the picture at the screen's edges.
    if (picture.x < screen.x - CartoucheStretchSlack || picture.y < screen.y - CartoucheStretchSlack
        || picture.x + picture.width > screen.x + screen.width + CartoucheStretchSlack
        || picture.y + picture.height > screen.y + screen.height + CartoucheStretchSlack) return NO;
    BOOL wide = fabs(picture.width - screen.width) <= CartoucheStretchSlack;
    BOOL tall = fabs(picture.height - screen.height) <= CartoucheStretchSlack;
    return wide != tall;
}

/// The transform that stretches the view of the picture at PICTURE, about
/// its center, to SCREEN.
static CartoucheStretchTransform CartoucheStretchedPictureTransform(CartoucheStretchRect picture, CartoucheStretchRect screen) {
    return (CartoucheStretchTransform){
        screen.width / picture.width, 0, 0, screen.height / picture.height,
        (screen.x + screen.width / 2) - (picture.x + picture.width / 2),
        (screen.y + screen.height / 2) - (picture.y + picture.height / 2),
    };
}

/// The game's view among the views of ROOT: the one whose layer is a Metal
/// layer, nxnative's DmGameView.
static id<CartoucheStretchView> CartoucheStretchedPictureGameView(id<CartoucheStretchView> root) {
    Class metal = NSClassFromString(@"CAMetalLayer");
    if (!metal) return nil;
    for (id<CartoucheStretchView> view in [root subviews]) {
        if ([[view layer] isKindOfClass:metal]) return view;
    }
    return nil;
}

/// LINE in the game's log, nxnative's log.txt, once until it changes.
static void CartoucheStretchedPictureSay(NSString *line) {
    if ([line isEqualToString:said]) return;
    said = line;
    NSLog(@"[Cartouche] %@", line);
}

/// The game's view unstretched where it shows now, as large: on a TV, whose
/// view fits the picture there, before this or after, as it lays itself out
/// again.
static void CartoucheStretchedPictureUnstretch(id<CartoucheStretchView> game) {
    CartoucheStretchTransform now = [game transform];
    if (now.a == 1 && now.b == 0 && now.c == 0 && now.d == 1 && now.tx == 0 && now.ty == 0) return;
    CartoucheStretchRect shown = [game frame];
    [game setTransform:CartoucheStretchIdentity];
    [game setFrame:shown];
    id<CartoucheStretchView> tv = [game superview];
    [tv setNeedsLayout];
}

/// The picture's rectangle the gamepad PAD is to map a finger on the game
/// to, the game's view stretched or not: the whole screen stretched, else
/// PICTURE, where nxnative has just put the game's view, which is SEPARATED
/// from the controls or PLACED by the player as it says.
static CartoucheStretchRect CartoucheStretchedPictureLayOut(id<CartoucheStretchView> pad, CartoucheStretchRect picture,
                                                            BOOL separated, BOOL placed) {
    id<CartoucheStretchView> root = [pad superview];
    if (!root) return picture;
    id<CartoucheStretchView> game = CartoucheStretchedPictureGameView(root);
    if (!game) {
        // On a TV, whose view lays the picture out.
        id<CartoucheStretchView> away = gameView;
        if (away) CartoucheStretchedPictureUnstretch(away);
        CartoucheStretchedPictureSay(@"the picture on a TV keeps its shape");
        return picture;
    }
    gameView = game;
    CartoucheStretchRect screen = [root bounds];
    BOOL stretches = CartoucheStretchedPictureFits(screen, picture, separated, placed);
    // nxnative has just set the view's frame, which UIKit sizes by the
    // view's transform: its size, its place and its stretch, each set.
    CartoucheStretchRect size = [game bounds];
    size.width = picture.width;
    size.height = picture.height;
    [game setTransform:stretches ? CartoucheStretchedPictureTransform(picture, screen) : CartoucheStretchIdentity];
    [game setBounds:size];
    [game setCenter:(CartoucheStretchPoint){ picture.x + picture.width / 2, picture.y + picture.height / 2 }];
    if (stretches) {
        CartoucheStretchedPictureSay([NSString stringWithFormat:@"the picture, %.0fx%.0f points, stretched to the screen's %.0fx%.0f, "
                                      "and a finger on the game with it", picture.width, picture.height, screen.width, screen.height]);
        return screen;
    }
    CartoucheStretchedPictureSay([NSString stringWithFormat:@"the picture keeps its shape, %.0fx%.0f points on a screen of %.0fx%.0f%@",
                                  picture.width, picture.height, screen.width, screen.height,
                                  separated ? @", above the controls" : placed ? @", where the player placed it" : @""]);
    return picture;
}

/// -[DmGamepad arrange:], as nxnative's front end lays the gamepad out.
static void CartoucheStretchedPictureArrange(id pad, SEL _cmd, CartoucheStretchLayout layout) {
    layout.game = CartoucheStretchedPictureLayOut(pad, layout.game, layout.separated, layout.customPicture);
    arrange(pad, _cmd, layout);
}

/// The same, before nxnative's Custom viewport.
static void CartoucheStretchedPictureArrangeOlder(id pad, SEL _cmd, CartoucheStretchOlderLayout layout) {
    layout.game = CartoucheStretchedPictureLayOut(pad, layout.game, layout.separated, NO);
    arrangeOlder(pad, _cmd, layout);
}

/// The flags of nxnative's layout that METHOD, the gamepad's arrange:,
/// takes, by its type: 3 since nxnative's 6e416dc7, 2 before; 0 for a type
/// this file does not know.
static int CartoucheStretchedPictureFlags(Method method) {
    char *type = method_copyArgumentType(method, 2);
    if (!type) return 0;
    NSString *found = @(type);
    free(type);
    // A structure, whatever its name ("?" for nxnative's), and its fields.
    NSRange name = [found rangeOfString:@"="];
    if (![found hasPrefix:@"{"] || name.location == NSNotFound) return 0;
    NSString *fields = [found substringFromIndex:NSMaxRange(name)];
    NSString *number = @(@encode(double));
    NSString *rect = [NSString stringWithFormat:@"{CGRect={CGPoint=%1$@%1$@}{CGSize=%1$@%1$@}}", number];
    NSString *flag = @(@encode(BOOL));
    for (int flags = 2; flags <= 3; flags++) {
        NSMutableString *layout = [NSMutableString stringWithFormat:@"%@%@", rect, rect];
        for (int i = 0; i < flags; i++) [layout appendString:flag];
        [layout appendString:@"}"];
        if ([fields isEqualToString:layout]) return flags;
    }
    return 0;
}

BOOL CartoucheStretchedPictureStretch(Class pad) {
    if (!pad) return NO;
    if (pad == stretched || pad == stretchedOlder) return YES;
    Method method = class_getInstanceMethod(pad, NSSelectorFromString(@"arrange:"));
    if (!method) return NO;
    switch (CartoucheStretchedPictureFlags(method)) {
        case 3:
            // One gamepad of each layout: a game has one.
            if (stretched) return NO;
            stretched = pad;
            arrange = (void (*)(id, SEL, CartoucheStretchLayout))method_setImplementation(method, (IMP)CartoucheStretchedPictureArrange);
            return YES;
        case 2:
            if (stretchedOlder) return NO;
            stretchedOlder = pad;
            arrangeOlder = (void (*)(id, SEL, CartoucheStretchOlderLayout))
                method_setImplementation(method, (IMP)CartoucheStretchedPictureArrangeOlder);
            return YES;
        default:
            return NO;
    }
}
