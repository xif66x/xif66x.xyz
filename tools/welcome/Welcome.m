// One-time welcome banner, built once per tool (see build.sh).
// Loaded next to the tool's own dylib; it hooks nothing and links only system frameworks.
#import <UIKit/UIKit.h>
#import "config.h" // XW_NAME, XW_KEY, XW_TINT, XW_PREFS (only tools with a page in Settings), xw_icon, and class names that are unique per tool

static UIWindow *gWindow;
static NSString *const kBusy = @"xif66x.welcome.visible"; // shared by all tools in this process
static const CGFloat kMargin = 36; // room for the glow around the card

#ifdef XW_PREFS
// For a tool with a page in Settings: the scene where that page is on screen
static UIWindowScene *XWPageScene(UIViewController *controller, NSString *prefs) {
    if (!controller) return nil;
    if ([[NSBundle bundleForClass:controller.class].bundlePath.lastPathComponent isEqualToString:prefs] && controller.viewIfLoaded.window)
        return controller.viewIfLoaded.window.windowScene;
    for (UIViewController *child in controller.childViewControllers) {
        UIWindowScene *scene = XWPageScene(child, prefs);
        if (scene) return scene;
    }
    return XWPageScene(controller.presentedViewController, prefs);
}
#endif

static UIWindowScene *XWScene(void) {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class] || scene.activationState != UISceneActivationStateForegroundActive) continue;
        UIWindowScene *ws = (UIWindowScene *)scene;
        if (ws.screen != UIScreen.mainScreen) continue;
#ifdef XW_PREFS
        for (UIWindow *window in ws.windows) {
            UIWindowScene *page = XWPageScene(window.rootViewController, XW_PREFS);
            if (page) return page;
        }
#else
        return ws;
#endif
    }
    return nil;
}

// The tool's color mixed with another gray level: 0 = black, 1 = white
static UIColor *XWMix(CGFloat gray, CGFloat amount) {
    CGFloat (^part)(int) = ^CGFloat(int shift) { return ((XW_TINT >> shift) & 0xff) / 255.0 * (1 - amount) + gray * amount; };
    return [UIColor colorWithRed:part(16) green:part(8) blue:part(0) alpha:1];
}

// Both logos are drawn on a 24-point grid
static UIImage *XWLogo(BOOL instagram, CGFloat size) {
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(size, size)];
    return [[renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        CGContextScaleCTM(context.CGContext, size / 24, size / 24);
        if (instagram) {
            UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(3, 3, 18, 18) cornerRadius:5.5];
            [path appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(7.8, 7.8, 8.4, 8.4)]];
            path.lineWidth = 2;
            [path stroke];
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(16, 5.6, 2.4, 2.4)] fill];
        } else {
            static const CGFloat outer[][2] = {{17.8, 3}, {21.1, 3}, {13.9, 11.2}, {22.4, 21}, {15.8, 21}, {10.6, 14.3}, {4.7, 21}, {1.4, 21}, {9.1, 12.2}, {1, 3}, {7.8, 3}, {12.5, 9.2}};
            static const CGFloat inner[][2] = {{16.6, 19.1}, {18.4, 19.1}, {6.9, 4.8}, {5, 4.8}};
            UIBezierPath *path = [UIBezierPath bezierPath];
            for (int i = 0; i < 12; i++) { CGPoint p = {outer[i][0], outer[i][1]}; if (i) [path addLineToPoint:p]; else [path moveToPoint:p]; }
            [path closePath];
            for (int i = 0; i < 4; i++) { CGPoint p = {inner[i][0], inner[i][1]}; if (i) [path addLineToPoint:p]; else [path moveToPoint:p]; }
            [path closePath];
            path.usesEvenOddFillRule = YES;
            [path fill];
        }
    }] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

@interface XWCard : UIView // dark gradient that starts from the tool's color
@end
@implementation XWCard
+ (Class)layerClass { return CAGradientLayer.class; }
@end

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

- (UIView *)account:(NSString *)handle title:(NSString *)title logo:(UIImage *)logo action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.backgroundColor = [UIColor colorWithWhite:1 alpha:0.08];
    button.layer.cornerRadius = 13;
    button.layer.cornerCurve = kCACornerCurveContinuous;
    button.accessibilityLabel = [NSString stringWithFormat:@"%@ %@", title, handle];
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];

    UIImageView *image = [[UIImageView alloc] initWithImage:logo];
    image.tintColor = XWMix(1, 0.4);
    [image setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    // Isolated as left-to-right, otherwise Arabic layout moves the @ to the end
    UILabel *user = [self label:[NSString stringWithFormat:@"\u2066%@\u2069", handle]
                           font:[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold] color:UIColor.whiteColor];
    user.numberOfLines = 1;
    user.adjustsFontSizeToFitWidth = YES;
    user.minimumScaleFactor = 0.7;
    UIStackView *content = [[UIStackView alloc] initWithArrangedSubviews:@[image, user]];
    content.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    content.alignment = UIStackViewAlignmentCenter;
    content.spacing = 6;
    content.userInteractionEnabled = NO;
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [button addSubview:content];
    [NSLayoutConstraint activateConstraints:@[
        [button.heightAnchor constraintEqualToConstant:42],
        [content.centerXAnchor constraintEqualToAnchor:button.centerXAnchor],
        [content.centerYAnchor constraintEqualToAnchor:button.centerYAnchor],
        [content.widthAnchor constraintLessThanOrEqualToAnchor:button.widthAnchor constant:-14],
    ]];
    return button;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.clearColor;

    _card = [XWCard new];
    _card.translatesAutoresizingMaskIntoConstraints = NO;
    CAGradientLayer *layer = (CAGradientLayer *)_card.layer;
    layer.colors = @[(id)XWMix(0.03, 0.78).CGColor, (id)[UIColor colorWithRed:0.043 green:0.051 blue:0.071 alpha:1].CGColor];
    layer.startPoint = CGPointMake(0.3, 0);
    layer.endPoint = CGPointMake(0.6, 0.8);
    layer.cornerRadius = 28;
    layer.cornerCurve = kCACornerCurveContinuous;
    layer.borderWidth = 1;
    layer.borderColor = [XWMix(0, 0) colorWithAlphaComponent:0.45].CGColor;
    layer.shadowColor = XWMix(0, 0).CGColor;
    layer.shadowOpacity = 0.45;
    layer.shadowRadius = 16;
    layer.shadowOffset = CGSizeZero;
    [self.view addSubview:_card];

    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage imageWithData:[NSData dataWithBytes:xw_icon length:xw_icon_len] scale:3]];
    icon.layer.cornerRadius = 13;
    icon.layer.cornerCurve = kCACornerCurveContinuous;
    icon.clipsToBounds = YES;
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    UIView *glow = [UIView new]; // the icon clips its corners, so its glow needs a view of its own
    glow.layer.shadowColor = XWMix(0, 0).CGColor;
    glow.layer.shadowOpacity = 0.6;
    glow.layer.shadowRadius = 11;
    glow.layer.shadowOffset = CGSizeZero;
    glow.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, 56, 56) cornerRadius:13].CGPath;
    [glow addSubview:icon];

    UILabel *name = [self label:XW_NAME font:[UIFont systemFontOfSize:23 weight:UIFontWeightBold] color:UIColor.whiteColor];
    name.numberOfLines = 1;
    name.adjustsFontSizeToFitWidth = YES;
    UIStackView *titles = [[UIStackView alloc] initWithArrangedSubviews:@[
        [self label:@"أهلًا بك في" font:[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold] color:XWMix(1, 0.4)],
        name,
        [self label:@"الأداة من تطوير xif66x" font:[UIFont systemFontOfSize:13] color:[UIColor colorWithWhite:1 alpha:0.62]],
    ]];
    titles.axis = UILayoutConstraintAxisVertical;
    titles.spacing = 1;

    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    [close setImage:[UIImage systemImageNamed:@"xmark" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightBold]] forState:UIControlStateNormal];
    close.tintColor = [UIColor colorWithWhite:1 alpha:0.85];
    close.accessibilityLabel = @"إغلاق";
    [close addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
    UIView *circle = [UIView new]; // looks 28 points wide, but the button takes touches on 44
    circle.backgroundColor = [UIColor colorWithWhite:1 alpha:0.12];
    circle.layer.cornerRadius = 14;
    circle.userInteractionEnabled = NO;
    circle.translatesAutoresizingMaskIntoConstraints = NO;
    [close insertSubview:circle atIndex:0];
    close.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *header = [[UIStackView alloc] initWithArrangedSubviews:@[glow, titles, [UIView new]]]; // the last view leaves room for the close button
    header.alignment = UIStackViewAlignmentCenter;
    header.spacing = 13;

    UIStackView *accounts = [[UIStackView alloc] initWithArrangedSubviews:@[
        [self account:@"@xif66x" title:@"حسابي في الانستا" logo:XWLogo(YES, 17) action:@selector(openInstagram)],
        [self account:@"@alfaylasoof95" title:@"حسابي في اكس" logo:XWLogo(NO, 14) action:@selector(openX)],
    ]];
    accounts.distribution = UIStackViewDistributionFillEqually;
    accounts.spacing = 9;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[header, accounts]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 15;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    // Arabic layout whatever the language of the app is
    for (UIView *v in @[header, titles, accounts, stack]) v.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    [_card addSubview:stack];
    [_card addSubview:close]; // the titles stop before it, see the constraint below

    [NSLayoutConstraint activateConstraints:@[
        [_card.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:kMargin],
        [_card.leftAnchor constraintEqualToAnchor:self.view.leftAnchor constant:kMargin],
        [_card.rightAnchor constraintEqualToAnchor:self.view.rightAnchor constant:-kMargin],
        [stack.topAnchor constraintEqualToAnchor:_card.topAnchor constant:18],
        [stack.bottomAnchor constraintEqualToAnchor:_card.bottomAnchor constant:-18],
        [stack.leftAnchor constraintEqualToAnchor:_card.leftAnchor constant:18],
        [stack.rightAnchor constraintEqualToAnchor:_card.rightAnchor constant:-18],
        [glow.widthAnchor constraintEqualToConstant:56],
        [glow.heightAnchor constraintEqualToConstant:56],
        [icon.widthAnchor constraintEqualToAnchor:glow.widthAnchor],
        [icon.heightAnchor constraintEqualToAnchor:glow.heightAnchor],
        [icon.centerXAnchor constraintEqualToAnchor:glow.centerXAnchor],
        [icon.centerYAnchor constraintEqualToAnchor:glow.centerYAnchor],
        [titles.leftAnchor constraintGreaterThanOrEqualToAnchor:close.rightAnchor],
        [close.topAnchor constraintEqualToAnchor:_card.topAnchor constant:8],
        [close.leftAnchor constraintEqualToAnchor:_card.leftAnchor constant:8],
        [close.widthAnchor constraintEqualToConstant:44],
        [close.heightAnchor constraintEqualToConstant:44],
        [circle.widthAnchor constraintEqualToConstant:28],
        [circle.heightAnchor constraintEqualToConstant:28],
        [circle.centerXAnchor constraintEqualToAnchor:close.centerXAnchor],
        [circle.centerYAnchor constraintEqualToAnchor:close.centerYAnchor],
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

// Tries again until the app is active (or the tool's page in Settings is open) and no other tool's banner is showing
static void XWTry(void) {
    NSMutableDictionary *shared = NSThread.mainThread.threadDictionary;
    UIApplication *app = UIApplication.sharedApplication;
    BOOL ready = app && !shared[kBusy] && app.applicationState == UIApplicationStateActive;
    UIWindowScene *scene = ready ? XWScene() : nil;
    if (!scene) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ XWTry(); });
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
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ XWTry(); });
    }
}
