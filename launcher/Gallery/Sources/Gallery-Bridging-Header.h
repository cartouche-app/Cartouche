//
//  Gallery-Bridging-Header.h
//  CartoucheGallery
//
//  The private Security calls CartoucheDevice.swift makes, which
//  LiveContainer declares in FoundationPrivate.h. The gallery answers them
//  as an iPhone with Increased Memory Limit would.
//
//  And where the main thread is, which the UI tests' watch looks at while
//  the main thread is held (GalleryMainThread.h).
//
//  And Cartouche's screen over a game in its place whose controller
//  disconnected, which the game's process shows
//  (launcher/Guest/CartoucheControllerPauseScreen.h), and that game's Home
//  button and its screen (launcher/Guest/CartoucheInPlaceHome.h).
//

#include <CoreFoundation/CoreFoundation.h>

#include "GalleryMainThread.h"
#import "../../Guest/CartoucheControllerPauseScreen.h"
#import "../../Guest/CartoucheInPlaceHome.h"

static inline void *SecTaskCreateFromSelf(CFAllocatorRef allocator) {
    return NULL;
}

static inline CFTypeRef SecTaskCopyValueForEntitlement(void *task, CFStringRef key, CFErrorRef *error) {
    return CFRetain(kCFBooleanTrue);
}
