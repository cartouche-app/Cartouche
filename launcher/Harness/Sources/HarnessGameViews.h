//
//  HarnessGameViews.h
//  CartoucheHarness
//
//  The views of nxnative's iOS front end whose picture Cartouche's code in
//  the game's process stretches (launcher/Guest/CartoucheStretchedPictureView.m),
//  as the harness stands them in for its tests (Tests/StretchedPictureTests.swift,
//  through HarnessStretchedPicture.swift): the game's view, a view of Metal
//  (front_ios.m, DmGameView), and the gamepad's view, which keeps the
//  picture's rectangle of the layout it is given (DmGamepad.m, arrange:),
//  in nxnative's layout since its 6e416dc7 (3 December 2026), in the one
//  before, and with an arrange: that takes something else.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// nxnative's DmLayout (DmLayout.h): where the picture is, where the
/// controls are, and whether the picture is above them, the safe area its
/// top alone, and the picture placed by the player (Custom viewport).
typedef struct {
    CGRect game, controls;
    BOOL separated, topSafeOnly, customPicture;
} HarnessPadLayout;

/// The same before nxnative's 6e416dc7, without Custom viewport.
typedef struct {
    CGRect game, controls;
    BOOL separated, topSafeOnly;
} HarnessOlderPadLayout;

/// The game's view: its layer is Metal's, as nxnative's.
@interface HarnessGameView : UIView
@end

/// The gamepad's view, of nxnative's layout.
@interface HarnessPad : UIView
/// The picture's rectangle of the last layout it was given, which it maps a
/// finger on the game to.
@property (nonatomic, readonly) CGRect picture;
- (void)arrange:(HarnessPadLayout)layout;
@end

/// The gamepad's view, of nxnative's layout before 6e416dc7.
@interface HarnessOlderPad : UIView
@property (nonatomic, readonly) CGRect picture;
- (void)arrange:(HarnessOlderPadLayout)layout;
@end

/// A gamepad's view whose arrange: takes the picture's rectangle alone.
@interface HarnessOtherPad : UIView
@property (nonatomic, readonly) CGRect picture;
- (void)arrange:(CGRect)picture;
@end

NS_ASSUME_NONNULL_END
