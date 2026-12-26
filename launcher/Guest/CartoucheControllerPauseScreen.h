//
//  CartoucheControllerPauseScreen.h
//  Cartouche
//
//  A game started in Cartouche's place that loses its last controller
//  while the player plays pauses, with Cartouche's own screen over it
//  (CartoucheControllerPauseScreen.m, docs/decisions/207.md). The
//  launcher's harness calls these too (launcher/Harness/Tests/
//  InPlacePauseTests.swift), and its gallery shows the screen
//  (launcher/Gallery).
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// The file, in the game's data folder, that Cartouche writes as Play
/// starts the game (launcher/Sources/CartoucheControllerPauseInPlace.swift):
/// whether the player's switch is on, System › While a game runs, and the
/// screen's words in Cartouche's language.
extern NSString *const CartoucheControllerPauseFile;
/// The record of the pauses, in the game's data folder, which Cartouche
/// reads as it opens again after the game (CartoucheTelemetry.swift).
extern NSString *const CartoucheControllerPauseRecordFile;
/// How long a game on screen goes without a controller before it pauses:
/// CartoucheControllerLoss.delay's 3 seconds.
extern const NSTimeInterval CartoucheControllerPauseDelay;

/// From now on, follows the game whose own scene is SCENE, a UIWindowScene,
/// whose delegate DELEGATE is nxnative's, with CONTROLLERS connected now,
/// as the file in its data folder HOME says. NO when nothing is followed:
/// the player turned the pause off, or this process lacks UIKit's calls
/// the screen needs, or DELEGATE is of another class than the one followed
/// before.
BOOL CartoucheControllerPauseFollow(id scene, id delegate, NSString *home, NSUInteger controllers);

/// The game has CONTROLLERS connected now: as one connects or goes.
void CartoucheControllerPauseControllersChanged(NSUInteger controllers);

/// The game's scene became active (YES), or resigned active (NO), as iOS
/// says it: the game in front, or behind Control Center, another app or
/// the lock screen.
void CartoucheControllerPauseInFront(BOOL inFront);

/// Resume, on the screen: the game again, played on the screen from then
/// on, until a controller connects.
void CartoucheControllerPauseResume(void);

/// The player brought the game back from another pause, its Home button's
/// (CartoucheInPlaceHome.m): it is played as it is now, on the screen
/// without a controller, until one connects.
void CartoucheControllerPausePlayedOn(void);

/// Whether the game is paused for its controller.
BOOL CartoucheControllerPauseIsPaused(void);

/// The window of the screen over the game while it is paused for its
/// controller, nil otherwise.
id _Nullable CartoucheControllerPauseWindow(void);

/// The screen's content, a UIView: the game's name, when there is one, the
/// MESSAGE and RESUME, whose touch calls ACTION. The window shows it over
/// the game, and the gallery over a stand-in. Nil when this process lacks
/// UIKit's calls it needs.
id _Nullable CartoucheControllerPauseView(NSString *_Nullable game, NSString *message, NSString *resume,
                                          void (^action)(void));

/// Stops following the game: it is given back, if it was paused, and the
/// screen goes. For the tests.
void CartoucheControllerPauseEnd(void);

NS_ASSUME_NONNULL_END
