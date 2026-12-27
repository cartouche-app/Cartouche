// A small iPad app that reopens itself as LiveContainer does to start a game
// in its place (LCSharedUtils.m, launchToGuestAppWithClassicMode:), to see
// what visionOS shows of it. Thrown away after the experiment.
//
// Blue window: the launcher. Green window: the game, a process of the same
// app started with "selected" in its preferences.
#import <AVFAudio/AVFAudio.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <objc/runtime.h>
#import <signal.h>
#import <stdatomic.h>
#import <unistd.h>

@interface _LSOpenConfiguration : NSObject
@property (nonatomic, copy) NSDictionary *frontBoardOptions;
@end
@interface LSApplicationWorkspace : NSObject
+ (instancetype)defaultWorkspace;
- (void)openApplicationWithBundleIdentifier:(NSString *)identifier
                              configuration:(_LSOpenConfiguration *)configuration
                          completionHandler:(void (^)(BOOL success, NSError *error))handler;
@end

@interface NSObject (LCSharedUtils)
+ (BOOL)launchToGuestAppWithClassicMode:(NSUInteger)classicMode;
@end

static NSString *gDocuments;
static NSString *gRole = @"start";
static NSString *gVariant = @"";
static FILE *gFile;

static void Log(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
static void Log(NSString *format, ...) {
    va_list arguments;
    va_start(arguments, format);
    NSString *line = [[NSString alloc] initWithFormat:format arguments:arguments];
    va_end(arguments);
    static NSDateFormatter *clock;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        clock = [NSDateFormatter new];
        clock.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        clock.dateFormat = @"HH:mm:ss.SSS";
    });
    @synchronized (clock) {
        fprintf(gFile, "%s %d %s: %s\n", [clock stringFromDate:NSDate.date].UTF8String, getpid(), gRole.UTF8String, line.UTF8String);
        fflush(gFile);
    }
}

static NSString *Short(NSString *identifier) {
    return identifier.length > 8 ? [identifier substringToIndex:8] : identifier ?: @"none";
}

static NSString *StateName(UISceneActivationState state) {
    switch (state) {
        case UISceneActivationStateForegroundActive: return @"active";
        case UISceneActivationStateForegroundInactive: return @"inactive";
        case UISceneActivationStateBackground: return @"background";
        case UISceneActivationStateUnattached: return @"unattached";
    }
    return @"?";
}

static void LogScenes(NSString *why) {
    UIApplication *app = UIApplication.sharedApplication;
    NSMutableArray *scenes = [NSMutableArray array];
    for (UIScene *scene in app.connectedScenes) {
        NSString *more = @"";
        if ([scene isKindOfClass:UIWindowScene.class]) {
            UIWindowScene *windowScene = (UIWindowScene *)scene;
            more = [NSString stringWithFormat:@" %@ windows %lu", NSStringFromCGSize(windowScene.coordinateSpace.bounds.size),
                    (unsigned long)windowScene.windows.count];
        }
        [scenes addObject:[NSString stringWithFormat:@"%@ %@%@", Short(scene.session.persistentIdentifier),
                           StateName(scene.activationState), more]];
    }
    NSMutableArray *sessions = [NSMutableArray array];
    for (UISceneSession *session in app.openSessions) {
        [sessions addObject:Short(session.persistentIdentifier)];
    }
    Log(@"%@: app %ld, scenes [%@], open sessions [%@]", why, (long)app.applicationState,
        [scenes componentsJoinedByString:@", "], [sessions componentsJoinedByString:@", "]);
}

// MARK: The game

static _Atomic int gTicks, gFrames, gNil;
static _Atomic long gLongestWait;

@interface GameView : UIView
@end
@implementation GameView
+ (Class)layerClass { return CAMetalLayer.class; }
@end

@interface GameController : UIViewController
@property CADisplayLink *link;
@property UILabel *label;
@property AVAudioEngine *engine;
@end
@implementation GameController
- (void)loadView { self.view = [[GameView alloc] initWithFrame:CGRectMake(0, 0, 800, 600)]; }
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.greenColor;
    self.label = [[UILabel alloc] initWithFrame:self.view.bounds];
    self.label.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.label.textAlignment = NSTextAlignmentCenter;
    self.label.font = [UIFont boldSystemFontOfSize:60];
    self.label.textColor = UIColor.blackColor;
    self.label.numberOfLines = 0;
    self.label.text = [NSString stringWithFormat:@"GAME %d", getpid()];
    [self.view addSubview:self.label];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    LogScenes(@"viewDidAppear");
    if (self.link) return;
    self.link = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
    [self.link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    CAMetalLayer *layer = (CAMetalLayer *)self.view.layer;
    layer.device = MTLCreateSystemDefaultDevice();
    layer.pixelFormat = MTLPixelFormatBGRA8Unorm;
    CGFloat scale = self.view.traitCollection.displayScale;
    layer.drawableSize = CGSizeMake(self.view.bounds.size.width * scale, self.view.bounds.size.height * scale);
    Log(@"Metal device %@, drawable %@", layer.device.name, NSStringFromCGSize(layer.drawableSize));
    [NSThread detachNewThreadWithBlock:^{ [GameController drawTo:layer]; }];
    // Sound, as a game makes it.
    NSError *error = nil;
    [AVAudioSession.sharedInstance setCategory:AVAudioSessionCategoryPlayback error:&error];
    [AVAudioSession.sharedInstance setActive:YES error:&error];
    self.engine = [AVAudioEngine new];
    __block double phase = 0;
    AVAudioFormat *format = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:48000 channels:1];
    AVAudioSourceNode *tone = [[AVAudioSourceNode alloc] initWithFormat:format renderBlock:^OSStatus(BOOL *silence, const AudioTimeStamp *time, AVAudioFrameCount count, AudioBufferList *data) {
        float *samples = data->mBuffers[0].mData;
        for (AVAudioFrameCount i = 0; i < count; i++) { samples[i] = 0.05f * (float)sin(phase); phase += 2 * M_PI * 440 / 48000; }
        return noErr;
    }];
    [self.engine attachNode:tone];
    [self.engine connect:tone to:self.engine.mainMixerNode format:format];
    BOOL started = [self.engine startAndReturnError:&error];
    Log(@"sound %@ (%@)", started ? @"on" : @"off", error.localizedDescription);
}
- (void)tick:(CADisplayLink *)link { atomic_fetch_add(&gTicks, 1); }
+ (void)drawTo:(CAMetalLayer *)layer {
    id<MTLCommandQueue> queue = [layer.device newCommandQueue];
    int number = 0;
    while (1) {
        @autoreleasepool {
            CFTimeInterval start = CACurrentMediaTime();
            id<CAMetalDrawable> drawable = [layer nextDrawable];
            long wait = (long)((CACurrentMediaTime() - start) * 1000);
            if (wait > atomic_load(&gLongestWait)) atomic_store(&gLongestWait, wait);
            if (!drawable) { atomic_fetch_add(&gNil, 1); continue; }
            MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
            pass.colorAttachments[0].texture = drawable.texture;
            pass.colorAttachments[0].loadAction = MTLLoadActionClear;
            pass.colorAttachments[0].storeAction = MTLStoreActionStore;
            pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0.6 + 0.4 * ((number++ / 30) % 2), 0, 1);
            id<MTLCommandBuffer> buffer = [queue commandBuffer];
            [[buffer renderCommandEncoderWithDescriptor:pass] endEncoding];
            [buffer presentDrawable:drawable];
            [buffer commit];
            atomic_fetch_add(&gFrames, 1);
        }
        usleep(12000);
    }
}
@end

// MARK: The launcher

static void Kill(void) { raise(SIGKILL); }

static void OpenSelf(int times, void (^then)(void)) {
    _LSOpenConfiguration *configuration = [NSClassFromString(@"_LSOpenConfiguration") new];
    LSApplicationWorkspace *workspace = [NSClassFromString(@"LSApplicationWorkspace") defaultWorkspace];
    NSString *identifier = NSBundle.mainBundle.bundleIdentifier;
    for (int i = 0; i < times; i++) {
        [workspace openApplicationWithBundleIdentifier:identifier configuration:configuration completionHandler:^(BOOL success, NSError *error) {
            Log(@"open %d answered: %d %@", i, success, error);
            then();
        }];
    }
}

static void After(double seconds, void (^block)(void)) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(seconds * NSEC_PER_SEC)), dispatch_get_main_queue(), block);
}

static void Suspend(void) {
    [UIApplication.sharedApplication performSelector:NSSelectorFromString(@"suspend")];
}

static void DestroyScenes(void) {
    for (UISceneSession *session in UIApplication.sharedApplication.openSessions) {
        [UIApplication.sharedApplication requestSceneSessionDestruction:session options:nil errorHandler:^(NSError *error) {
            Log(@"destruction refused: %@", error);
        }];
    }
}

static void Go(NSString *variant) {
    Log(@"goes: %@", variant);
    LogScenes(@"before");
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    [defaults setObject:@"game" forKey:@"selected"];
    [defaults setObject:variant forKey:@"variant"];
    [defaults synchronize];
    if ([variant hasPrefix:@"open"]) {
        // open2, open3, open4...: that many opens sent at once, and the end
        // at the first answer.
        OpenSelf([variant substringFromIndex:4].intValue, ^{ Kill(); });
    } else if ([variant hasPrefix:@"double-kill"]) {
        OpenSelf(2, ^{ Kill(); });
    } else if ([variant isEqualToString:@"single-kill"]) {
        OpenSelf(1, ^{ Kill(); });
    } else if ([variant isEqualToString:@"double-exit"]) {
        OpenSelf(2, ^{ exit(0); });
    } else if ([variant isEqualToString:@"double-late-kill"]) {
        OpenSelf(2, ^{ After(1, ^{ Kill(); }); });
    } else if ([variant isEqualToString:@"suspend-double-kill"]) {
        Suspend();
        After(1.5, ^{ LogScenes(@"suspended"); OpenSelf(2, ^{ Kill(); }); });
    } else if ([variant isEqualToString:@"destroy-double-kill"]) {
        DestroyScenes();
        After(1.5, ^{ LogScenes(@"destroyed"); OpenSelf(2, ^{ Kill(); }); });
    } else if ([variant isEqualToString:@"exit-outside"]) {
        exit(0);
    } else if ([variant isEqualToString:@"kill-outside"]) {
        Kill();
    } else if ([variant isEqualToString:@"suspend-exit-outside"]) {
        Suspend();
        After(1.5, ^{ LogScenes(@"suspended"); exit(0); });
    } else if ([variant isEqualToString:@"destroy-exit-outside"]) {
        DestroyScenes();
        After(1.5, ^{ LogScenes(@"destroyed"); exit(0); });
    } else {
        Log(@"unknown variant");
    }
}

@interface LauncherController : UIViewController
@end
@implementation LauncherController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blueColor;
    UILabel *label = [[UILabel alloc] initWithFrame:self.view.bounds];
    label.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    label.textAlignment = NSTextAlignmentCenter;
    label.font = [UIFont boldSystemFontOfSize:60];
    label.textColor = UIColor.whiteColor;
    label.text = [NSString stringWithFormat:@"LAUNCHER %d", getpid()];
    [self.view addSubview:label];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    LogScenes(@"viewDidAppear");
}
@end

// MARK: The ways to ask for a window

#ifdef GUEST
static BOOL SeveralScenes(id self, SEL _cmd) { return YES; }

static void BenchAsk(NSString *way) {
    UIScene *scene = UIApplication.sharedApplication.connectedScenes.anyObject;
    if ([way isEqualToString:@"open"]) {
        // As a tap on Cartouche's icon.
        NSBundle *cartouche = [(id)NSUserDefaults.class performSelector:NSSelectorFromString(@"lcMainBundle")];
        [[NSClassFromString(@"LSApplicationWorkspace") defaultWorkspace]
            openApplicationWithBundleIdentifier:cartouche.bundleIdentifier
                                  configuration:[NSClassFromString(@"_LSOpenConfiguration") new]
                              completionHandler:^(BOOL success, NSError *error) {
            Log(@"bench: open answered: %d %@", success, error);
        }];
        return;
    }
    // UIKit, as it is for an app of one scene, and told it allows several.
    Method several = class_getInstanceMethod(UIApplication.class, @selector(supportsMultipleScenes));
    IMP before = [way isEqualToString:@"forced"] ? method_setImplementation(several, (IMP)SeveralScenes) : NULL;
    [UIApplication.sharedApplication requestSceneSessionActivation:scene.session userActivity:nil options:nil errorHandler:^(NSError *error) {
        Log(@"bench: %@ refused: %@ %ld %@", way, error.domain, (long)error.code, error.localizedDescription);
    }];
    if (before) method_setImplementation(several, before);
}

static void Bench(NSMutableArray<NSString *> *ways) {
    UIScene *scene = UIApplication.sharedApplication.connectedScenes.anyObject;
    if (scene.activationState != UISceneActivationStateBackground) {
        Log(@"bench ends: the window is %@", StateName(scene.activationState));
        return;
    }
    if (!ways.count) {
        Log(@"bench ends: the window never came back");
        return;
    }
    NSString *way = ways.firstObject;
    [ways removeObjectAtIndex:0];
    Log(@"bench: asks by %@", way);
    BenchAsk(way);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        UIScene *now = UIApplication.sharedApplication.connectedScenes.anyObject;
        Log(@"bench: 3 s after %@ the window is %@", way, StateName(now.activationState));
        Bench(ways);
    });
}
#endif

#ifdef GUEST
// The Home button of a game in Cartouche's place, as the player uses it: it
// pauses the game, and its second choice closes it and opens Cartouche.
static void GoBack(void) {
    void (*ask)(NSInteger) = dlsym(RTLD_DEFAULT, "CartoucheInPlaceHomeAsk");
    void (*move)(NSInteger) = dlsym(RTLD_DEFAULT, "CartoucheInPlaceHomeMove");
    BOOL (*paused)(void) = dlsym(RTLD_DEFAULT, "CartoucheInPlaceHomeIsPaused");
    if (ask) ask(0);
    BOOL works = move && paused && paused();
    Log(@"back: its Home button is %@, the game %@", ask ? @"there" : @"not there", works ? @"pauses" : @"does not pause");
    After(4, ^{
        LogScenes(@"back");
        if (works) {
            move(1);
            move(2);
        } else {
            [(id)NSClassFromString(@"LCSharedUtils") launchToGuestAppWithClassicMode:0];
        }
    });
}
#endif

// MARK: The app

static void AskForWindow(UIScene *scene) {
    Log(@"asks for its own window");
    [UIApplication.sharedApplication requestSceneSessionActivation:scene.session userActivity:nil options:nil errorHandler:^(NSError *error) {
        Log(@"activation refused: %@", error);
    }];
}

@interface SceneDelegate : UIResponder <UIWindowSceneDelegate>
@property (nonatomic) UIWindow *window;
@end
@implementation SceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    Log(@"scene %@ connects, state %@, %@", Short(session.persistentIdentifier), StateName(scene.activationState), options);
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = [gRole isEqualToString:@"game"] ? [GameController new] : [LauncherController new];
    [self.window makeKeyAndVisible];
}
- (void)sceneDidBecomeActive:(UIScene *)scene {
    Log(@"scene %@ active", Short(scene.session.persistentIdentifier));
    static BOOL once;
    if (!once && [gRole isEqualToString:@"game"] && [gVariant hasSuffix:@"early"]) AskForWindow(scene);
    once = YES;
}
- (void)sceneWillResignActive:(UIScene *)scene { Log(@"scene %@ resigns active", Short(scene.session.persistentIdentifier)); }
- (void)sceneWillEnterForeground:(UIScene *)scene { Log(@"scene %@ to the foreground", Short(scene.session.persistentIdentifier)); }
- (void)sceneDidEnterBackground:(UIScene *)scene {
    Log(@"scene %@ in the background", Short(scene.session.persistentIdentifier));
    if ([gRole isEqualToString:@"game"] && [gVariant hasSuffix:@"late"]) AskForWindow(scene);
}
- (void)sceneDidDisconnect:(UIScene *)scene { Log(@"scene %@ disconnects", Short(scene.session.persistentIdentifier)); }
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@end
@implementation AppDelegate {
    NSTimer *_timer;
    int _seconds;
}
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    LogScenes(@"didFinishLaunching");
    BOOL onVision = NO;
    if (@available(iOS 26.1, *)) onVision = NSProcessInfo.processInfo.isiOSAppOnVision;
    Log(@"%@ %@, on vision %d, several scenes %d", UIDevice.currentDevice.model, UIDevice.currentDevice.systemVersion, onVision, application.supportsMultipleScenes);
    _timer = [NSTimer scheduledTimerWithTimeInterval:1 repeats:YES block:^(NSTimer *timer) { [self second]; }];
    return YES;
}
- (UISceneConfiguration *)application:(UIApplication *)application configurationForConnectingSceneSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    Log(@"a session asks for its configuration: %@", Short(session.persistentIdentifier));
    UISceneConfiguration *configuration = [[UISceneConfiguration alloc] initWithName:@"Default" sessionRole:session.role];
#ifndef GUEST  // the guest's comes from its own Info.plist, as nxnative's
    configuration.delegateClass = SceneDelegate.class;
#endif
    return configuration;
}
- (void)second {
    _seconds++;
    if ([gRole isEqualToString:@"game"]) {
        if (_seconds <= 25) {
            LogScenes([NSString stringWithFormat:@"second %d: ticks %d, frames %d, no drawable %d, longest wait %ld ms", _seconds,
                       atomic_exchange(&gTicks, 0), atomic_exchange(&gFrames, 0), atomic_exchange(&gNil, 0), atomic_exchange(&gLongestWait, 0)]);
        }
#ifdef GUEST
        NSString *back = [gDocuments stringByAppendingPathComponent:@"back.txt"];
        if ([NSFileManager.defaultManager fileExistsAtPath:back]) {
            [NSFileManager.defaultManager removeItemAtPath:back error:nil];
            GoBack();
        }
        if (_seconds == 5) {
            NSUserDefaults *lc = [(id)NSUserDefaults.class performSelector:NSSelectorFromString(@"lcUserDefaults")];
            NSString *ways = [lc stringForKey:@"CartoucheEssaiBench"] ?: @"none";
            if (![ways isEqualToString:@"none"]) Bench([[ways componentsSeparatedByString:@","] mutableCopy]);
        }
#endif
        if (_seconds == 3 && [gVariant isEqualToString:@"double-kill-activate"]) {
            Log(@"asks for its own scene");
            UIScene *scene = UIApplication.sharedApplication.connectedScenes.anyObject;
            [UIApplication.sharedApplication requestSceneSessionActivation:scene.session userActivity:nil options:nil errorHandler:^(NSError *error) {
                Log(@"activation refused: %@", error);
            }];
        }
        if (_seconds == 3 && [gVariant isEqualToString:@"double-kill-new-scene"]) {
            Log(@"asks for a new scene");
            [UIApplication.sharedApplication requestSceneSessionActivation:nil userActivity:nil options:nil errorHandler:^(NSError *error) {
                Log(@"new scene refused: %@", error);
            }];
        }
        return;
    }
    if (_seconds <= 3) LogScenes([NSString stringWithFormat:@"second %d", _seconds]);
    NSString *go = [gDocuments stringByAppendingPathComponent:@"go.txt"];
    NSString *variant = [NSString stringWithContentsOfFile:go encoding:NSUTF8StringEncoding error:nil];
    if (variant) {
        [NSFileManager.defaultManager removeItemAtPath:go error:nil];
        Go([variant stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]);
    }
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        gDocuments = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
        gFile = fopen([gDocuments stringByAppendingPathComponent:@"log.txt"].fileSystemRepresentation, "a");
#ifdef GUEST
        gRole = @"game";
        Log(@"starts, main bundle %@", NSBundle.mainBundle.bundleIdentifier);
        return UIApplicationMain(argc, argv, nil, NSStringFromClass(AppDelegate.class));
#endif
        NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
        if ([defaults stringForKey:@"selected"]) {
            [defaults removeObjectForKey:@"selected"];
            [defaults synchronize];
            gRole = @"game";
            gVariant = [defaults stringForKey:@"variant"] ?: @"";
            // A game LiveContainer starts keeps its files in a folder of its
            // own, UIKit's record of its scenes among them.
            NSString *home = [gDocuments stringByAppendingPathComponent:@"game-home"];
            [NSFileManager.defaultManager createDirectoryAtPath:[home stringByAppendingPathComponent:@"Library/Caches"] withIntermediateDirectories:YES attributes:nil error:nil];
            [NSFileManager.defaultManager createDirectoryAtPath:[home stringByAppendingPathComponent:@"Documents"] withIntermediateDirectories:YES attributes:nil error:nil];
            setenv("CFFIXED_USER_HOME", home.fileSystemRepresentation, 1);
            setenv("HOME", home.fileSystemRepresentation, 1);
        } else {
            gRole = @"launcher";
        }
        Log(@"starts");
        return UIApplicationMain(argc, argv, nil, NSStringFromClass(AppDelegate.class));
    }
}
