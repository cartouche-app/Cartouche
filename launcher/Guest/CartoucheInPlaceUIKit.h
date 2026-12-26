//
//  CartoucheInPlaceUIKit.h
//  Cartouche
//
//  UIKit, as Cartouche's code in the process of a game started in its place
//  calls it (CartoucheInPlaceScreen.m, CartoucheInPlaceHome.m), found at
//  run time: app/scripts/prepare.sh copies that code into LiveContainer's
//  Tweaks folder, which builds into LiveContainerShared, loaded in every
//  LiveContainer process before UIKit. Like CartoucheUprightGame.m, it
//  links neither UIKit nor GameController: the classes come from
//  NSClassFromString, the names from dlsym, and the calls are those
//  declared here. A CGFloat is a double on every device iOS 15 runs on.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// UIKit's numbers, as its headers give them.
enum {
    CartoucheUIKitSceneActive = 0,              // UISceneActivationStateForegroundActive
    CartoucheUIKitSceneInactive = 1,            // UISceneActivationStateForegroundInactive
    CartoucheUIKitAllButUpsideDown = 26,        // UIInterfaceOrientationMaskAllButUpsideDown
    CartoucheUIKitHorizontal = 0,               // UILayoutConstraintAxisHorizontal
    CartoucheUIKitVertical = 1,                 // UILayoutConstraintAxisVertical
    CartoucheUIKitStackCentered = 3,            // UIStackViewAlignmentCenter
    CartoucheUIKitStackFillEqually = 1,         // UIStackViewDistributionFillEqually
    CartoucheUIKitPriorityHigh = 750,           // UILayoutPriorityDefaultHigh
    CartoucheUIKitTextCentered = 1,             // NSTextAlignmentCenter
    CartoucheUIKitCapsule = 4,                  // UIButtonConfigurationCornerStyleCapsule
    CartoucheUIKitLarge = 3,                    // UIButtonConfigurationSizeLarge
    CartoucheUIKitTitleCentered = 2,            // UIButtonConfigurationTitleAlignmentCenter
    CartoucheUIKitSymbolBold = 7,               // UIImageSymbolWeightBold
    CartoucheUIKitSpinner = 100,                // UIActivityIndicatorViewStyleMedium
    CartoucheUIKitFontBold = 1 << 1,            // UIFontDescriptorTraitBold
    CartoucheUIKitTouchDown = 1 << 0,           // UIControlEventTouchDown
    CartoucheUIKitTouchUpOutside = 1 << 7,      // UIControlEventTouchUpOutside
    CartoucheUIKitTouchCancel = 1 << 8,         // UIControlEventTouchCancel
    CartoucheUIKitPrimaryAction = 1 << 13,      // UIControlEventPrimaryActionTriggered
    CartoucheUIKitAllowInteraction = 1 << 1,    // UIViewAnimationOptionAllowUserInteraction
    CartoucheUIKitFromCurrentState = 1 << 2,    // UIViewAnimationOptionBeginFromCurrentState
};

/// NSDirectionalEdgeInsets.
typedef struct {
    double top, leading, bottom, trailing;
} CartoucheUIKitInsets;

/// CGRect.
typedef struct {
    double x, y, width, height;
} CartoucheUIKitRect;

/// The calls on UIKit's objects.
@protocol CartoucheUIKit
- (NSInteger)activationState;                            // UIScene
- (NSArray *)windows;                                    // UIWindowScene
- (instancetype)initWithWindowScene:(id)scene;           // UIWindow
- (double)windowLevel;
- (void)setWindowLevel:(double)level;
- (void)setRootViewController:(nullable id)controller;
- (nullable id)rootViewController;
- (void)setHidden:(BOOL)hidden;
- (BOOL)isHidden;
- (NSUInteger)supportedInterfaceOrientations;            // UIViewController
- (id)view;
- (void)setView:(id)view;
- (void)setNeedsStatusBarAppearanceUpdate;
- (void)setNeedsUpdateOfSupportedInterfaceOrientations;
- (void)setBackgroundColor:(id)color;                    // UIView, UIBackgroundConfiguration
- (void)addSubview:(id)view;
- (void)removeFromSuperview;
- (nullable id)superview;
- (CartoucheUIKitRect)bounds;
- (id)layer;
- (void)setAlpha:(double)alpha;
- (void)setUserInteractionEnabled:(BOOL)enabled;
- (void)setTranslatesAutoresizingMaskIntoConstraints:(BOOL)translates;
- (void)setAccessibilityViewIsModal:(BOOL)modal;
- (void)setAccessibilityLabel:(NSString *)label;
- (void)setAccessibilityIdentifier:(NSString *)identifier;
- (void)setTintColor:(id)color;
- (id)safeAreaLayoutGuide;
- (id)centerXAnchor;
- (id)centerYAnchor;
- (id)leadingAnchor;
- (id)trailingAnchor;
- (id)widthAnchor;
- (id)heightAnchor;
- (id)topAnchor;
- (id)bottomAnchor;
- (id)constraintEqualToAnchor:(id)anchor;                // NSLayoutAnchor
- (id)constraintEqualToAnchor:(id)anchor constant:(double)constant;
- (id)constraintLessThanOrEqualToAnchor:(id)anchor;
- (id)constraintGreaterThanOrEqualToAnchor:(id)anchor constant:(double)constant;
- (id)constraintLessThanOrEqualToAnchor:(id)anchor constant:(double)constant;
- (id)constraintEqualToConstant:(double)constant;
- (id)constraintLessThanOrEqualToConstant:(double)constant;
- (id)constraintGreaterThanOrEqualToConstant:(double)constant;
- (void)setPriority:(float)priority;                     // NSLayoutConstraint
- (void)setCornerRadius:(double)radius;                  // CALayer
- (void)setCornerCurve:(NSString *)curve;
- (instancetype)initWithImage:(nullable id)image;        // UIImageView
- (void)setText:(NSString *)text;                        // UILabel
- (void)setTextColor:(id)color;
- (void)setFont:(id)font;
- (void)setNumberOfLines:(NSInteger)lines;
- (void)setTextAlignment:(NSInteger)alignment;
- (void)setAdjustsFontForContentSizeCategory:(BOOL)adjusts;
- (instancetype)initWithArrangedSubviews:(NSArray *)views;   // UIStackView
- (void)addArrangedSubview:(id)view;
- (void)setAxis:(NSInteger)axis;
- (void)setAlignment:(NSInteger)alignment;
- (void)setDistribution:(NSInteger)distribution;
- (void)setSpacing:(double)spacing;
- (void)setCustomSpacing:(double)spacing afterView:(id)view;
- (instancetype)initWithActivityIndicatorStyle:(NSInteger)style;   // UIActivityIndicatorView
- (void)setColor:(id)color;
- (void)startAnimating;
- (void)setTitle:(NSString *)title;                      // UIButtonConfiguration
- (void)setImage:(nullable id)image;
- (void)setBaseBackgroundColor:(id)color;
- (void)setBaseForegroundColor:(id)color;
- (void)setCornerStyle:(NSInteger)style;
- (void)setButtonSize:(NSInteger)size;
- (void)setTitleAlignment:(NSInteger)alignment;
- (void)setContentInsets:(CartoucheUIKitInsets)insets;
- (id)background;
- (void)setBackground:(id)background;
- (void)setStrokeColor:(id)color;                        // UIBackgroundConfiguration
- (void)setStrokeWidth:(double)width;
- (id)configuration;                                     // UIButton
- (void)setConfiguration:(id)configuration;
- (void)addTarget:(id)target action:(SEL)action forControlEvents:(NSUInteger)events;   // UIControl
- (id)fontDescriptor;                                    // UIFont
- (nullable id)fontDescriptorWithSymbolicTraits:(uint32_t)traits; // UIFontDescriptor
@end

/// The class methods, on UIKit's classes.
@protocol CartoucheUIKitClasses
+ (id)colorWithRed:(double)red green:(double)green blue:(double)blue alpha:(double)alpha;   // UIColor
+ (id)whiteColor;
+ (id)colorWithWhite:(double)white alpha:(double)alpha;
+ (id)preferredFontForTextStyle:(NSString *)style;       // UIFont
+ (id)fontWithDescriptor:(id)descriptor size:(double)size;
+ (nullable id)systemImageNamed:(NSString *)name withConfiguration:(id)configuration;   // UIImage
+ (id)configurationWithPointSize:(double)size;           // UIImageSymbolConfiguration
+ (id)configurationWithPointSize:(double)size weight:(NSInteger)weight;
+ (id)filledButtonConfiguration;                         // UIButtonConfiguration
+ (id)plainButtonConfiguration;
+ (id)buttonWithConfiguration:(id)configuration primaryAction:(nullable id)action;   // UIButton
+ (void)activateConstraints:(NSArray *)constraints;      // NSLayoutConstraint
+ (void)animateWithDuration:(NSTimeInterval)duration     // UIView
                      delay:(NSTimeInterval)delay
                    options:(NSUInteger)options
                 animations:(void (^)(void))animations
                 completion:(void (^_Nullable)(BOOL finished))completion;
@end

/// One of UIKit's classes, for its class methods.
static inline Class<CartoucheUIKitClasses> _Nullable CartoucheUIKitClass(NSString *name) {
    return (Class<CartoucheUIKitClasses>)NSClassFromString(name);
}

/// Where SYMBOL is, one of UIKit's or GameController's names, numbers or
/// functions, NULL when nothing this process has loaded holds it
/// (CartoucheInPlaceScreen.m). On the main thread.
void *_Nullable CartoucheUIKitSymbol(const char *symbol);

/// One of UIKit's names, a notification's or a text style's, as UIKit
/// itself holds it.
static inline NSString *_Nullable CartoucheUIKitName(const char *symbol) {
    NSString *__unsafe_unretained *name = (NSString *__unsafe_unretained *)CartoucheUIKitSymbol(symbol);
    return name ? *name : nil;
}

NS_ASSUME_NONNULL_END
