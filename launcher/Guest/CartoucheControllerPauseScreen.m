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
//  The pause, the screen over the game and the record of the pauses are
//  CartoucheInPlaceScreen.m's, shared with the game's Home button, which
//  pauses it too (CartoucheInPlaceHome.m): a game its player paused there
//  does not pause for its controller. The screen's words are those
//  Cartouche wrote in the game's data folder as Play started it, in
//  Cartouche's language (launcher/Sources/
//  CartoucheControllerPauseInPlace.swift). Each pause goes in the game's
//  log too, nxnative's log.txt, whose standard error it is.
//
//  app/scripts/prepare.sh copies this folder into LiveContainer's Tweaks
//  folder, which builds into LiveContainerShared, loaded in every
//  LiveContainer process before UIKit: this file links neither UIKit nor
//  GameController. CartoucheGameInPlace.m starts it in a game in
//  Cartouche's place. It needs neither LiveContainer nor a game, so that the
//  launcher's harness runs it in a scene of its own, with a scene delegate
//  of its own (launcher/Harness/Tests/InPlacePauseTests.swift), and its
//  gallery shows the screen.
//

@import Foundation;
#include <time.h>
#import "CartoucheControllerPauseScreen.h"
#import "CartoucheInPlaceScreen.h"

NSString *const CartoucheControllerPauseFile = @"Library/Cartouche/ControllerPause.plist";
NSString *const CartoucheControllerPauseRecordFile = @"Library/Cartouche/ControllerPauses.plist";
const NSTimeInterval CartoucheControllerPauseDelay = 3;

static BOOL following;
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
/// The game is paused for its controller.
static BOOL pausedForController;

static uint64_t CartouchePauseNow(void) {
    return clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
}

id CartoucheControllerPauseView(NSString *game, NSString *message, NSString *resume, void (^action)(void)) {
    return CartoucheInPlaceView(@"gamecontroller.fill", game, message, @[[CartoucheInPlaceChoice choiceWithTitle:resume action:action]]);
}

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
    id view = CartoucheControllerPauseView(gameName, messageText, resumeText, ^{
        CartoucheControllerPauseResume();
    });
    if (!view || !CartoucheInPlacePause(view, recordPath, nil)) return;
    pausedForController = YES;
    NSLog(@"[Cartouche] no controller for 3 seconds: the game paused in Cartouche's place, Cartouche's screen over it, until a controller connects or the player resumes it");
}

/// The pause ends, as ENDING says: "controller", a controller connected,
/// or "resume", the player touched Resume. The game comes back to where
/// iOS says its scene is.
static void CartouchePauseEndPause(NSString *ending) {
    if (!pausedForController) return;
    pausedForController = NO;
    lostSince = 0;
    lookGeneration++;
    NSTimeInterval seconds = CartoucheInPlaceComeBack(ending);
    NSLog(@"[Cartouche] the game comes back after %.0f seconds paused for its controller: %@", seconds,
          [ending isEqualToString:@"controller"] ? @"a controller connected" : @"Resume, on the screen");
}

static void CartouchePauseLookAgain(uint64_t generation) {
    if (generation != lookGeneration || !following || CartoucheInPlaceIsPaused() || !inFrontNow || controllerCount > 0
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
    if (!CartoucheInPlaceFollow(scene, delegate)) return NO;
    id game = plist[@"game"];
    gameName = [game isKindOfClass:NSString.class] ? game : nil;
    messageText = text(@"message", @"Paused: the controller disconnected. Connect it again to play on.");
    resumeText = text(@"resume", @"Resume");
    recordPath = [home stringByAppendingPathComponent:CartoucheControllerPauseRecordFile];
    inFrontNow = CartoucheInPlaceIsInFront();
    controllerCount = controllers;
    hadController = controllers > 0;
    following = YES;
    return YES;
}

void CartoucheControllerPauseControllersChanged(NSUInteger controllers) {
    controllerCount = controllers;
    if (!following) return;
    if (pausedForController) {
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
    if (!inFront || pausedForController) return;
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
    if (!following || !pausedForController) return;
    // Played on the screen from now on, until a controller connects.
    hadController = controllerCount > 0;
    CartouchePauseEndPause(@"resume");
}

void CartoucheControllerPausePlayedOn(void) {
    if (!following || pausedForController) return;
    hadController = controllerCount > 0;
    lostSince = 0;
    lookGeneration++;
}

BOOL CartoucheControllerPauseIsPaused(void) {
    return pausedForController;
}

id CartoucheControllerPauseWindow(void) {
    return pausedForController ? CartoucheInPlaceWindow() : nil;
}

void CartoucheControllerPauseEnd(void) {
    if (pausedForController) CartoucheInPlaceEnd();
    pausedForController = NO;
    following = NO;
    lostSince = 0;
    lookGeneration++;
    hadController = NO;
    controllerCount = 0;
    inFrontNow = NO;
    recordPath = nil;
}
