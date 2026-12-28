// One-time welcome banner, built once per tool (see build.sh).
// Loaded next to the tool's own dylib; it hooks nothing and links only system frameworks.
#import <UIKit/UIKit.h>
#import "config.h" // XW_NAME, XW_KEY, xw_icon, and class names that are unique per tool

static UIWindow *gWindow;
static NSString *const kBusy = @"xif66x.welcome.visible"; // shared by all tools in this process
static const CGFloat kMargin = 24; // room for the shadow around the card

static BOOL XWIsSpringBoard(void) {
    return [NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.springboard"];
}

static BOOL XWIsLocked(void) {
    Class cls = NSClassFromString(@"SBLockScreenManager");
    if (![cls respondsToSelector:@selector(sharedInstance)]) return NO;
    id manager = [cls performSelector:@selector(sharedInstance)];
    SEL sel = NSSelectorFromString(@"isUILocked");
    if (![manager respondsToSelector:sel]) return NO;
    return ((BOOL (*)(id, SEL))[manager methodForSelector:sel])(manager, sel);
}

static UIWindowScene *XWScene(void) {
    UIWindowScene *best = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        UIWindowScene *ws = (UIWindowScene *)scene;
        if (ws.screen != UIScreen.mainScreen) continue;
        if (ws.activationState == UISceneActivationStateForegroundActive) return ws;
        if (!best) best = ws;
    }
    return XWIsSpringBoard() ? best : nil;
}

@interface XWWindow : UIWindow
@end
@implementation XWWindow
- (BOOL)_canAffectStatusBarAppearance { return NO; }
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    return hit == self || hit == self.rootViewController.view ? nil : hit; // the margin is not ours
}
@end

@interface XWController : UIViewController
@end
@implementation XWController {
    UIView *_card;
    BOOL _closing;
}

- (UILabel *)label:(NSString *)text font:(UIFont *)font color:(UIColor *)color {
    UILabel *label = [UILabel new];
    label.text = text;
    label.font = font;
    label.textColor = color;
    label.numberOfLines = 0;
    label.textAlignment = NSTextAlignmentRight;
    return label;
}

- (UIView *)accountRow:(NSString *)title handle:(NSString *)handle action:(SEL)action {
    UIButton *row = [UIButton buttonWithType:UIButtonTypeSystem];
    row.backgroundColor = UIColor.tertiarySystemFillColor;
    row.layer.cornerRadius = 12;
    row.layer.cornerCurve = kCACornerCurveContinuous;
    row.accessibilityLabel = [NSString stringWithFormat:@"%@ %@", title, handle];
    [row addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];

    UILabel *name = [self label:title font:[UIFont systemFontOfSize:14] color:UIColor.labelColor];
    // Its own left-to-right label, otherwise Arabic layout moves the @ to the end
    UILabel *user = [self label:[NSString stringWithFormat:@"\u2066%@\u2069", handle]
                           font:[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold] color:UIColor.systemBlueColor];
    user.textAlignment = NSTextAlignmentLeft;
    [user setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    for (UILabel *l in @[name, user]) {
        l.translatesAutoresizingMaskIntoConstraints = NO;
        [row addSubview:l];
        [l.centerYAnchor constraintEqualToAnchor:row.centerYAnchor].active = YES;
    }
    [NSLayoutConstraint activateConstraints:@[
        [row.heightAnchor constraintEqualToConstant:40],
        [name.rightAnchor constraintEqualToAnchor:row.rightAnchor constant:-12],
        [user.leftAnchor constraintEqualToAnchor:row.leftAnchor constant:12],
        [name.leftAnchor constraintGreaterThanOrEqualToAnchor:user.rightAnchor constant:8],
    ]];
    return row;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.clearColor;

    _card = [UIView new];
    _card.translatesAutoresizingMaskIntoConstraints = NO;
    _card.layer.shadowColor = UIColor.blackColor.CGColor;
    _card.layer.shadowOpacity = 0.22;
    _card.layer.shadowRadius = 14;
    _card.layer.shadowOffset = CGSizeMake(0, 5);
    [self.view addSubview:_card];

    UIVisualEffectView *glass = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterial]];
    glass.translatesAutoresizingMaskIntoConstraints = NO;
    glass.layer.cornerRadius = 24;
    glass.layer.cornerCurve = kCACornerCurveContinuous;
    glass.clipsToBounds = YES;
    [_card addSubview:glass];

    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage imageWithData:[NSData dataWithBytes:xw_icon length:xw_icon_len] scale:3]];
    icon.layer.cornerRadius = 11;
    icon.layer.cornerCurve = kCACornerCurveContinuous;
    icon.clipsToBounds = YES;
    [icon.widthAnchor constraintEqualToConstant:48].active = YES;
    [icon.heightAnchor constraintEqualToConstant:48].active = YES;

    UIStackView *titles = [[UIStackView alloc] initWithArrangedSubviews:@[
        [self label:@"أهلًا بك في " XW_NAME font:[UIFont systemFontOfSize:17 weight:UIFontWeightBold] color:UIColor.labelColor],
        [self label:@"الأداة من تطوير xif66x" font:[UIFont systemFontOfSize:14] color:UIColor.secondaryLabelColor],
    ]];
    titles.axis = UILayoutConstraintAxisVertical;
    titles.spacing = 2;

    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    [close setImage:[UIImage systemImageNamed:@"xmark.circle.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:24]] forState:UIControlStateNormal];
    close.tintColor = UIColor.tertiaryLabelColor;
    close.accessibilityLabel = @"إغلاق";
    [close addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
    [close.widthAnchor constraintEqualToConstant:44].active = YES;
    [close.heightAnchor constraintEqualToConstant:44].active = YES;

    UIStackView *header = [[UIStackView alloc] initWithArrangedSubviews:@[icon, titles, close]];
    header.alignment = UIStackViewAlignmentCenter;
    header.spacing = 12;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[
        header,
        [self label:@"للتواصل:" font:[UIFont systemFontOfSize:13 weight:UIFontWeightMedium] color:UIColor.secondaryLabelColor],
        [self accountRow:@"حسابي في الانستا" handle:@"@xif66x" action:@selector(openInstagram)],
        [self accountRow:@"حسابي في اكس" handle:@"@alfaylasoof95" action:@selector(openX)],
    ]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 8;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    // Arabic layout whatever the language of the app is
    for (UIView *v in @[header, titles, stack]) v.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    [glass.contentView addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [_card.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:kMargin],
        [_card.leftAnchor constraintEqualToAnchor:self.view.leftAnchor constant:kMargin],
        [_card.rightAnchor constraintEqualToAnchor:self.view.rightAnchor constant:-kMargin],
        [glass.topAnchor constraintEqualToAnchor:_card.topAnchor],
        [glass.bottomAnchor constraintEqualToAnchor:_card.bottomAnchor],
        [glass.leftAnchor constraintEqualToAnchor:_card.leftAnchor],
        [glass.rightAnchor constraintEqualToAnchor:_card.rightAnchor],
        [stack.topAnchor constraintEqualToAnchor:glass.contentView.topAnchor constant:14],
        [stack.bottomAnchor constraintEqualToAnchor:glass.contentView.bottomAnchor constant:-14],
        [stack.leftAnchor constraintEqualToAnchor:glass.contentView.leftAnchor constant:14],
        [stack.rightAnchor constraintEqualToAnchor:glass.contentView.rightAnchor constant:-14],
    ]];

    UISwipeGestureRecognizer *swipe = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(close)];
    swipe.direction = UISwipeGestureRecognizerDirectionUp;
    [_card addGestureRecognizer:swipe];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(rotated) name:UIDeviceOrientationDidChangeNotification object:nil];
}

// The window covers only the card, so everything around it stays usable
- (void)place {
    UIWindowScene *scene = gWindow.windowScene;
    if (!scene) return;
    CGRect bounds = scene.coordinateSpace.bounds;
    CGFloat top = scene.statusBarManager.statusBarFrame.size.height;
    for (UIWindow *w in scene.windows) if (w != gWindow) top = MAX(top, w.safeAreaInsets.top);
    CGFloat width = MIN(bounds.size.width - 20, 420);
    CGFloat height = [_card systemLayoutSizeFittingSize:CGSizeMake(width, 0)
                          withHorizontalFittingPriority:UILayoutPriorityRequired
                                verticalFittingPriority:UILayoutPriorityFittingSizeLevel].height;
    gWindow.frame = CGRectMake((bounds.size.width - width) / 2 - kMargin, MAX(top, 16) + 6 - kMargin, width + 2 * kMargin, height + 2 * kMargin);
    [gWindow layoutIfNeeded];
}

- (void)rotated {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 2), dispatch_get_main_queue(), ^{ [self place]; });
}

- (void)appear {
    [self place];
    _card.alpha = 0;
    _card.transform = CGAffineTransformMakeTranslation(0, -80);
    [UIView animateWithDuration:0.55 delay:0 usingSpringWithDamping:0.8 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{
        self->_card.alpha = 1;
        self->_card.transform = CGAffineTransformIdentity;
    } completion:nil];
}

- (void)close {
    if (_closing) return;
    _closing = YES;
    [UIView animateWithDuration:0.25 animations:^{
        self->_card.alpha = 0;
        self->_card.transform = CGAffineTransformMakeTranslation(0, -80);
    } completion:^(BOOL finished) {
        [NSNotificationCenter.defaultCenter removeObserver:self];
        gWindow.hidden = YES;
        gWindow = nil;
        [NSThread.mainThread.threadDictionary removeObjectForKey:kBusy];
    }];
}

- (void)open:(NSString *)url {
    [UIApplication.sharedApplication openURL:[NSURL URLWithString:url] options:@{} completionHandler:nil];
    [self close];
}
- (void)openInstagram { [self open:@"https://instagram.com/xif66x"]; }
- (void)openX { [self open:@"https://x.com/alfaylasoof95"]; }
@end

// Tries again until the screen is ready: unlocked, active, and no other tool's banner showing
static void XWTry(void) {
    NSMutableDictionary *shared = NSThread.mainThread.threadDictionary;
    UIApplication *app = UIApplication.sharedApplication;
    BOOL ready = app && !shared[kBusy] && (XWIsSpringBoard() ? !XWIsLocked() : app.applicationState == UIApplicationStateActive);
    UIWindowScene *scene = ready ? XWScene() : nil;
    if (!scene) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ XWTry(); });
        return;
    }
    // Saved before anything is drawn, so a problem here can never repeat on every launch
    [NSUserDefaults.standardUserDefaults setBool:YES forKey:XW_KEY];
    [NSUserDefaults.standardUserDefaults synchronize];
    shared[kBusy] = @YES;

    XWController *controller = [XWController new];
    gWindow = [[XWWindow alloc] initWithWindowScene:scene];
    gWindow.windowLevel = UIWindowLevelAlert + 100;
    gWindow.backgroundColor = UIColor.clearColor;
    gWindow.rootViewController = controller;
    gWindow.hidden = NO; // never the key window, so the keyboard stays with the app
    [controller appear];
}

__attribute__((constructor)) static void XWInit(void) {
    @autoreleasepool {
        if ([NSUserDefaults.standardUserDefaults boolForKey:XW_KEY]) return;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ XWTry(); });
    }
}
