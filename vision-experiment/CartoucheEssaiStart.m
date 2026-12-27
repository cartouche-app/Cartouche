// For the experiment only (vision-experiment): starts CartoucheEssai once
// Cartouche runs.
#import <UIKit/UIKit.h>

__attribute__((constructor)) static void CartoucheEssaiStart(void) {
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidFinishLaunchingNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wundeclared-selector"
        [NSClassFromString(@"CartoucheEssai") performSelector:@selector(start)];
#pragma clang diagnostic pop
    }];
}
