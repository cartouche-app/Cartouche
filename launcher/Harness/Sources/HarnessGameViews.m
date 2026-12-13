//
//  HarnessGameViews.m
//  CartoucheHarness
//
//  nxnative's views, as the harness stands them in (HarnessGameViews.h).
//

#import <QuartzCore/QuartzCore.h>
#import "HarnessGameViews.h"

@implementation HarnessGameView

+ (Class)layerClass {
    return CAMetalLayer.class;
}

@end

@implementation HarnessPad

- (void)arrange:(HarnessPadLayout)layout {
    _picture = layout.game;
}

@end

@implementation HarnessOlderPad

- (void)arrange:(HarnessOlderPadLayout)layout {
    _picture = layout.game;
}

@end

@implementation HarnessOtherPad

- (void)arrange:(CGRect)picture {
    _picture = picture;
}

@end
