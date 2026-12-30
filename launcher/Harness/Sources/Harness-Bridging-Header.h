//
//  Harness-Bridging-Header.h
//  CartoucheHarness
//
//  What the launcher's Swift and LiveContainer's Swift files see of
//  Objective-C in the app: UIKit, as LiveContainer's own headers bring it
//  in; the private initializer of a game's preferences
//  (FoundationPrivate.h); the private Security calls CartoucheDevice.swift
//  makes, answered as an iPhone with Increased Memory Limit would, as the
//  launcher's gallery answers them; and how a game's process asks for the
//  keyboard, which brings it the controllers (launcher/LiveProcessSupport/
//  CartoucheGuestControllers.h); and how it mixes its sound with other
//  apps' (launcher/Guest/CartoucheOtherAudioSession.h), puts nxnative's
//  texts in its environment (launcher/Guest/CartoucheGameTextsEnvironment.h),
//  pauses a game in Cartouche's place as its last controller disconnects
//  (launcher/Guest/CartoucheControllerPauseScreen.h) or by its Home
//  button (launcher/Guest/CartoucheInPlaceHome.h), stretches its picture
//  (launcher/Guest/CartoucheStretchedPictureView.h), with views that stand
//  in for nxnative's (HarnessGameViews.h), and has the game save before
//  the player's quit ends it (launcher/Guest/CartoucheGameQuitRequest.h),
//  with a function that stands in for nxnative's (HarnessGameExit.h).
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "../../LiveProcessSupport/CartoucheGuestControllers.h"
#import "../../Guest/CartoucheOtherAudioSession.h"
#import "../../Guest/CartoucheGameTextsEnvironment.h"
#import "../../Guest/CartoucheControllerPauseScreen.h"
#import "../../Guest/CartoucheInPlaceHome.h"
#import "../../Guest/CartoucheStretchedPictureView.h"
#import "../../Guest/CartoucheGameQuitRequest.h"
#import "HarnessGameExit.h"
#import "HarnessGameViews.h"

@interface NSUserDefaults (HarnessPrivate)
- (instancetype)_initWithSuiteName:(NSString *)suiteName container:(NSURL *)container;
@end

static inline void *SecTaskCreateFromSelf(CFAllocatorRef allocator) {
    return NULL;
}

static inline CFTypeRef SecTaskCopyValueForEntitlement(void *task, CFStringRef key, CFErrorRef *error) {
    return CFRetain(kCFBooleanTrue);
}
