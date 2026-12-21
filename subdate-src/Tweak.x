#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "LDFormatter.h"

// The status bar clock is a _UIStatusBarStringView (a UILabel subclass).
@interface _UIStatusBarStringView : UILabel
@end

static NSDictionary *gPrefs = nil;
static NSHashTable *gTimeViews = nil;
static BOOL gApplying = NO;
static const void *kLDTimeText = &kLDTimeText;

static BOOL LDEnabled(void) { return [LDPref(gPrefs, @"enabled", @YES) boolValue]; }
static CGFloat LDFontSize(void) { return [LDPref(gPrefs, @"fontSize", @11) doubleValue]; }

// "12:46", "١٢:٤٦", "12:46 PM" ... (no line break, has ':' and a digit, short)
static BOOL LDLooksLikeTime(NSString *t) {
    if (t.length < 3 || t.length > 12) return NO;
    if ([t rangeOfString:@"\n"].location != NSNotFound) return NO;
    if ([t rangeOfString:@":"].location == NSNotFound) return NO;
    return [t rangeOfCharacterFromSet:[NSCharacterSet decimalDigitCharacterSet]].location != NSNotFound;
}

// Skip the green/blue "pill" clock (calls, screen recording, navigation...).
static BOOL LDInPill(UIView *v) {
    for (UIView *s = v.superview; s; s = s.superview) {
        NSString *n = NSStringFromClass([s class]);
        if ([n rangeOfString:@"Pill"].location != NSNotFound) return YES;
    }
    return NO;
}

static void LDApply(UILabel *label) {
    NSString *timeText = objc_getAssociatedObject(label, kLDTimeText);
    if (!timeText.length) return;
    NSString *date = LDEnabled() ? LDFormattedDate(gPrefs, [NSDate date]) : nil;

    gApplying = YES;
    if (!date.length) {
        label.numberOfLines = 1;
        label.attributedText = nil;
        label.text = timeText;
    } else {
        UIFont *timeFont = label.font ?: [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
        UIColor *color = label.textColor ?: [UIColor whiteColor];
        NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
        ps.alignment = NSTextAlignmentCenter;
        ps.lineSpacing = 0;
        ps.lineHeightMultiple = 0.85;
        NSMutableAttributedString *s = [[NSMutableAttributedString alloc] initWithString:timeText attributes:@{
            NSFontAttributeName: timeFont, NSForegroundColorAttributeName: color, NSParagraphStyleAttributeName: ps }];
        [s appendAttributedString:[[NSAttributedString alloc] initWithString:[@"\n" stringByAppendingString:date] attributes:@{
            NSFontAttributeName: [UIFont systemFontOfSize:LDFontSize() weight:UIFontWeightSemibold],
            NSForegroundColorAttributeName: color, NSParagraphStyleAttributeName: ps }]];
        label.numberOfLines = 2;
        label.textAlignment = NSTextAlignmentCenter;
        label.lineBreakMode = NSLineBreakByClipping;
        label.attributedText = s;
    }
    gApplying = NO;
    [label invalidateIntrinsicContentSize];
    [label setNeedsLayout];
    [label.superview setNeedsLayout];
}

static void LDRefreshAll(void) {
    for (UILabel *v in gTimeViews.allObjects) LDApply(v);
}

static void LDPrefsChanged(CFNotificationCenterRef c, void *o, CFStringRef n, const void *obj, CFDictionaryRef u) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if ([[NSBundle mainBundle].bundleIdentifier isEqualToString:@"com.apple.springboard"]) LDSyncSharedFile();
        gPrefs = LDReadPrefs();
        LDRefreshAll();
    });
}

%hook _UIStatusBarStringView
- (void)setText:(NSString *)text {
    %orig;
    if (gApplying) return;
    if (!LDLooksLikeTime(text) || LDInPill((UIView *)self)) {
        if (objc_getAssociatedObject(self, kLDTimeText)) {
            // This view stopped showing the clock: forget it.
            objc_setAssociatedObject(self, kLDTimeText, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
            [gTimeViews removeObject:self];
            ((UILabel *)self).numberOfLines = 1;
        }
        return;
    }
    objc_setAssociatedObject(self, kLDTimeText, text, OBJC_ASSOCIATION_COPY_NONATOMIC);
    [gTimeViews addObject:self];
    LDApply((UILabel *)self);
}

- (CGSize)intrinsicContentSize {
    CGSize s = %orig;
    if (objc_getAssociatedObject(self, kLDTimeText) && ((UILabel *)self).numberOfLines == 2) {
        CGSize fit = [((UILabel *)self).attributedText boundingRectWithSize:CGSizeMake(CGFLOAT_MAX, CGFLOAT_MAX)
            options:NSStringDrawingUsesLineFragmentOrigin context:nil].size;
        s.width = MAX(s.width, ceil(fit.width));
        s.height = MAX(s.height, ceil(fit.height));
    }
    return s;
}
%end

%ctor {
    @autoreleasepool {
        gTimeViews = [NSHashTable weakObjectsHashTable];
        if ([[NSBundle mainBundle].bundleIdentifier isEqualToString:@"com.apple.springboard"]) LDSyncSharedFile();
        gPrefs = LDReadPrefs();
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, LDPrefsChanged,
            CFSTR(LD_NOTIFY), NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
        %init;
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationSignificantTimeChangeNotification object:nil
            queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { LDRefreshAll(); }];
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification object:nil
            queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { gPrefs = LDReadPrefs(); LDRefreshAll(); }];
    }
}
