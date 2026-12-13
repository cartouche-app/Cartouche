//
//  CartoucheStretchedPictureView.h
//  Cartouche
//
//  The game's picture stretched to fill its screen in landscape, when the
//  player turns on Stretch the picture in the game's settings
//  (CartoucheStretchedPictureView.m). The launcher's harness calls these
//  too (launcher/Harness/Tests/StretchedPictureTests.swift).
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// The file, in the game's data folder, that says the player stretches the
/// game's picture: Cartouche writes it as Play starts the game
/// (launcher/Sources/CartoucheStretchedPicture.swift), and removes it
/// otherwise.
extern NSString *const CartoucheStretchedPictureFile;
/// Its key: YES while the player stretches the picture.
extern NSString *const CartoucheStretchedPictureKey;

/// Whether the file in the data folder HOME says to stretch the picture.
BOOL CartoucheStretchedPictureIsOn(NSString *home);

/// From now on, in the views of the game whose gamepad view is of the class
/// PAD, nxnative's DmGamepad, the picture fills the screen in landscape,
/// stretched, and the touches on the game's touch screen follow it. NO when
/// PAD has not the call nxnative's iOS front end lays the gamepad out with,
/// arrange:, taking one of the two layouts this file knows; YES again for a
/// class it stretches already.
BOOL CartoucheStretchedPictureStretch(Class _Nullable pad);

NS_ASSUME_NONNULL_END
