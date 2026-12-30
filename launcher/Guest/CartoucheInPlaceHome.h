//
//  CartoucheInPlaceHome.h
//  Cartouche
//
//  The Home button of a game started in Cartouche's place, which pauses the
//  game and brings the player back to Cartouche (CartoucheInPlaceHome.m,
//  docs/decisions/247.md). The launcher's harness calls these too
//  (launcher/Harness/Tests/InPlaceHomeTests.swift), and its gallery shows
//  the button and its screen (launcher/Gallery).
//

#import <Foundation/Foundation.h>
#import "CartoucheInPlaceScreen.h"

NS_ASSUME_NONNULL_BEGIN

/// The file, in the game's data folder, that Cartouche writes as Play
/// starts the game (launcher/Sources/CartoucheHomeInPlace.swift): the words
/// of the button and of its screen, in Cartouche's language.
extern NSString *const CartoucheInPlaceHomeFile;
/// The record of the button's pauses, in the game's data folder, which
/// Cartouche reads as it opens again after the game (CartoucheTelemetry.swift).
extern NSString *const CartoucheInPlaceHomeRecordFile;
/// How long the button stays, as the game shows, as it comes back to the
/// front or from a pause, and after a touch on it, before it fades away:
/// CartoucheGameScreen.homeStays's 3 seconds.
extern const NSTimeInterval CartoucheInPlaceHomeStays;
/// How long both sticks of a controller stay pressed in before they do what
/// the button does: CartoucheHomeHold.delay's second.
extern const NSTimeInterval CartoucheInPlaceHomeHoldDelay;
/// As the player goes back to Cartouche, how long the game has to say
/// whether it saves before it ends, how long to save, in front, which the
/// harness's tests shorten, and after how long the player may leave without
/// waiting, in seconds: CartoucheGameSaving's.
extern const int CartoucheInPlaceHomeAnswer;
extern int CartoucheInPlaceHomePatience;
extern const int CartoucheInPlaceHomeOffersToLeave;

/// How the player asked for Cartouche.
typedef NS_ENUM(NSInteger, CartoucheInPlaceHomeWay) {
    /// The button on the screen.
    CartoucheInPlaceHomeWayButton,
    /// A controller's Home button.
    CartoucheInPlaceHomeWayController,
    /// Both sticks of a controller, held in.
    CartoucheInPlaceHomeWaySticks,
};

/// From now on, the game whose own scene is SCENE, a UIWindowScene, whose
/// delegate DELEGATE is nxnative's, has a Home button, in the words of the
/// file in its data folder HOME. PAUSED is called as the button's pause
/// begins (YES) and ends (NO), with the game's return or its end. As the
/// player goes back to Cartouche, ASK asks the game whether it saves before
/// it ends: it calls SAVES if so, then ENDS once the game may end, on any
/// thread (CartoucheGameQuitAsk); then LEAVE ends the game and opens
/// Cartouche again. NO when there is no button: this process lacks UIKit's
/// calls it needs, or DELEGATE is of another class than the one followed
/// before.
BOOL CartoucheInPlaceHomeFollow(id scene, id delegate, NSString *home, void (^paused)(BOOL paused),
                                void (^ask)(void (^saves)(void), void (^ends)(void)), void (^leave)(void));

/// The game's scene became active, as iOS says it: the button shows again,
/// placed over the game's window if it was not yet.
void CartoucheInPlaceHomeCameToFront(void);

/// The player asked for Cartouche, WAY: the game pauses, under the button's
/// screen.
void CartoucheInPlaceHomeAsk(CartoucheInPlaceHomeWay way);

/// Both sticks of a controller are pressed in (YES), or no longer (NO).
void CartoucheInPlaceHomeSticks(BOOL held);

/// A controller with two sticks to press in is connected: the first one of
/// a start has a line over the button say what they do.
void CartoucheInPlaceHomeHasSticks(void);

/// A controller's MOVE on the button's screen, while it shows.
void CartoucheInPlaceHomeMove(CartoucheInPlaceMove move);

/// Resume, on the screen, or a controller's B or Home: the game again.
void CartoucheInPlaceHomeResume(void);

/// Whether the game is paused by its Home button.
BOOL CartoucheInPlaceHomeIsPaused(void);

/// The button, a UIButton, once it is over the game's window; and the line
/// over it while one shows.
id _Nullable CartoucheInPlaceHomeButton(void);
id _Nullable CartoucheInPlaceHomeHint(void);

/// Whether the button shows, rather than faded away.
BOOL CartoucheInPlaceHomeShows(void);

/// A button like the one over the game, LABEL what VoiceOver says of it,
/// and a line like the one over it, which says TEXT. The gallery shows them
/// over a stand-in. Nil when this process lacks UIKit's calls they need.
id _Nullable CartoucheInPlaceHomeMakeButton(NSString *label);
id _Nullable CartoucheInPlaceHomeMakeHint(NSString *text);

/// BUTTON over VIEW, the game's window, as the console's is over a game
/// behind it: at the bottom, in the middle; and HINT over BUTTON there.
void CartoucheInPlaceHomeAddButton(id button, id view);
void CartoucheInPlaceHomeAddHint(id hint, id button, id view);

/// The content of the button's screen, a UIView: the GAME's name, when
/// there is one, the MESSAGE, and what the player can do, RESUME and LEAVE,
/// the words of its two buttons, which call RESUMED and LEFT.
id _Nullable CartoucheInPlaceHomeView(NSString *_Nullable game, NSString *message, NSString *resume, NSString *leave,
                                      void (^resumed)(void), void (^left)(void));

/// Takes the button away and gives the game back, if it was paused. For
/// the tests.
void CartoucheInPlaceHomeEnd(void);

NS_ASSUME_NONNULL_END
