//
//  CartoucheInPlaceScreen.h
//  Cartouche
//
//  A screen of Cartouche's over a game started in its place, which pauses
//  under it (CartoucheInPlaceScreen.m): for its last controller, which
//  disconnected (CartoucheControllerPauseScreen.h, docs/decisions/207.md),
//  or for its Home button (CartoucheInPlaceHome.h, docs/decisions/247.md).
//  One at a time. The launcher's harness runs it (launcher/Harness/Tests),
//  and its gallery shows the screens (launcher/Gallery).
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// What the player can do on a screen: a button of it.
@interface CartoucheInPlaceChoice : NSObject
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) void (^action)(void);
+ (instancetype)choiceWithTitle:(NSString *)title action:(void (^)(void))action;
@end

/// The content of a screen, a UIView: SYMBOL, one of SF Symbols, the game's
/// name when there is one, the MESSAGE and the CHOICES, the first one
/// filled, as the one the screen proposes. The window shows it over the
/// game, and the gallery over a stand-in. Nil when this process lacks
/// UIKit's calls it needs.
id _Nullable CartoucheInPlaceView(NSString *symbol, NSString *_Nullable game, NSString *message,
                                  NSArray<CartoucheInPlaceChoice *> *choices);

/// What a controller does on a screen.
typedef NS_ENUM(NSInteger, CartoucheInPlaceMove) {
    /// The choice before the filled one is filled instead.
    CartoucheInPlaceMovePrevious,
    /// The one after it.
    CartoucheInPlaceMoveNext,
    /// The filled one, as a touch on it.
    CartoucheInPlaceMoveTake,
};

/// A controller's MOVE on VIEW, a screen's content.
void CartoucheInPlaceViewMove(id view, CartoucheInPlaceMove move);

/// VIEW, a screen's content, fits a screen WIDTH points wide: its choices,
/// each as large as the other, side by side, or one above the other on a
/// narrow one, over a game held upright. The screen's window calls it as
/// the game turns.
void CartoucheInPlaceViewFit(id view, double width);

/// VIEW, a screen's content, says MESSAGE from now on, with a spinner in
/// place of its choices.
void CartoucheInPlaceViewWait(id view, NSString *message);

/// VIEW, a screen's content that waits, has CHOICE under its spinner, for
/// a player who does not want to: until it waits again.
void CartoucheInPlaceViewOffer(id view, CartoucheInPlaceChoice *choice);

/// From now on, follows the game whose own scene is SCENE, a UIWindowScene,
/// whose delegate DELEGATE is nxnative's. NO when nothing is followed: this
/// process lacks UIKit's calls a screen needs, or DELEGATE is of another
/// class than the one followed before.
BOOL CartoucheInPlaceFollow(id scene, id delegate);

/// Whether the followed game is in front, as iOS says it now.
BOOL CartoucheInPlaceIsInFront(void);

/// The window of the followed game, once it has made it.
id _Nullable CartoucheInPlaceGameWindow(void);

/// Pauses the followed game, as nxnative pauses it when the player leaves
/// it, with VIEW, a screen's content, over it. RECORD, a path, is the file
/// the pause goes in, as it begins, every 15 seconds and as it ends, with
/// FIELDS. NO when it is paused already, or not followed.
BOOL CartoucheInPlacePause(id view, NSString *record, NSDictionary<NSString *, id> *_Nullable fields);

/// The pause ends as ENDING says, in its record: the game comes back to
/// where iOS says its scene is, and the screen goes. Returns how long it
/// lasted, in seconds.
NSTimeInterval CartoucheInPlaceComeBack(NSString *ending);

/// The paused game runs again, where iOS says its scene is, under the
/// screen, which stays: it saves before it ends. Its pause goes on in its
/// record, until CartoucheInPlaceEndGame.
void CartoucheInPlaceRunUnderScreen(void);

/// The pause ends as ENDING says, in its record, and the game does not come
/// back: it stays as it is, the screen over it, until its process ends.
void CartoucheInPlaceEndGame(NSString *ending);

/// Whether the game is paused, under a screen.
BOOL CartoucheInPlaceIsPaused(void);

/// The window of the screen over the game while it shows, nil otherwise.
id _Nullable CartoucheInPlaceWindow(void);

/// Stops following the game: it is given back, if it was paused, and the
/// screen goes. For the tests.
void CartoucheInPlaceEnd(void);

NS_ASSUME_NONNULL_END
