#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#include <roothide.h>
#import "LDFormatter.h"

@interface UIWindow (SDPrivate)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end

static NSDictionary *gPrefs = nil;
static NSHashTable *gTimeViews = nil;
static BOOL gApplying = NO;
static BOOL gIsSB = NO;
static const void *kLDTimeText = &kLDTimeText;

// ---- diagnostics (SpringBoard only, shown in the settings page) ----
static NSMutableDictionary *gDiag = nil;
static NSMutableArray *gSeen = nil;
static void LDDiagWrite(void) {
    if (!gIsSB || !gDiag) return;
    gDiag[@"updated"] = [NSDate date];
    gDiag[@"seen"] = [gSeen copy] ?: @[];
    [gDiag writeToFile:jbroot(@"/var/mobile/Library/Preferences/com.xif66x.subdate.status.plist") atomically:YES];
}
static void LDDiagSeen(UILabel *l, NSString *text) {
    if (!gIsSB || !text.length) return;
    NSString *line = [NSString stringWithFormat:@"%@: %@", NSStringFromClass([l class]), [text stringByReplacingOccurrencesOfString:@"\n" withString:@" / "]];
    if ([gSeen containsObject:line]) return;
    [gSeen insertObject:line atIndex:0];
    while (gSeen.count > 8) [gSeen removeLastObject];
}

static BOOL LDEnabled(void) { return [LDPref(gPrefs, @"enabled", @YES) boolValue]; }
static CGFloat LDFontSize(void) { return [LDPref(gPrefs, @"fontSize", @11) doubleValue]; }

// "23:24", "١١:١٧", "11:17 PM"...
static BOOL LDLooksLikeTime(NSString *t) {
    if (t.length < 3 || t.length > 12) return NO;
    if ([t rangeOfString:@"\n"].location != NSNotFound) return NO;
    if ([t rangeOfString:@":"].location == NSNotFound) return NO;
    return [t rangeOfCharacterFromSet:[NSCharacterSet decimalDigitCharacterSet]].location != NSNotFound;
}

// Is this label part of a status bar (and not the call / recording pill)?
static BOOL LDIsStatusBarLabel(UIView *v) {
    BOOL inBar = [NSStringFromClass([v class]) rangeOfString:@"StatusBar"].location != NSNotFound;
    for (UIView *s = v.superview; s; s = s.superview) {
        NSString *n = NSStringFromClass([s class]);
        if ([n rangeOfString:@"Pill"].location != NSNotFound) return NO;
        if ([n rangeOfString:@"StatusBar"].location != NSNotFound) inBar = YES;
    }
    return inBar;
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
        ps.lineHeightMultiple = 0.85;
        NSMutableAttributedString *s = [[NSMutableAttributedString alloc] initWithString:timeText attributes:@{
            NSFontAttributeName: timeFont, NSForegroundColorAttributeName: color, NSParagraphStyleAttributeName: ps }];
        [s appendAttributedString:[[NSAttributedString alloc] initWithString:[@"\n" stringByAppendingString:date] attributes:@{
            NSFontAttributeName: [UIFont systemFontOfSize:LDFontSize() weight:UIFontWeightSemibold],
            NSForegroundColorAttributeName: color, NSParagraphStyleAttributeName: ps }]];
        label.numberOfLines = 2;
        label.textAlignment = NSTextAlignmentCenter;
        label.lineBreakMode = NSLineBreakByClipping;
        label.clipsToBounds = NO;
        label.attributedText = s;
    }
    gApplying = NO;
    [label invalidateIntrinsicContentSize];
    [label setNeedsLayout];
    [label.superview setNeedsLayout];
    if (gIsSB) {
        gDiag[@"clockFound"] = @YES;
        gDiag[@"clockClass"] = NSStringFromClass([label class]);
        gDiag[@"lastDate"] = date ?: @"";
    }
}

// Called whenever any label's text changes.
static void LDCheck(UILabel *label, NSString *text) {
    if (gApplying) return;
    BOOL tracked = objc_getAssociatedObject(label, kLDTimeText) != nil;
    if (LDLooksLikeTime(text) && LDIsStatusBarLabel(label)) {
        objc_setAssociatedObject(label, kLDTimeText, text, OBJC_ASSOCIATION_COPY_NONATOMIC);
        [gTimeViews addObject:label];
        LDApply(label);
    } else if (tracked) {
        objc_setAssociatedObject(label, kLDTimeText, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
        [gTimeViews removeObject:label];
        label.numberOfLines = 1;
    }
}

static void LDScanView(UIView *v, BOOL inBar, int depth) {
    if (depth > 40) return;
    BOOL bar = inBar || [NSStringFromClass([v class]) rangeOfString:@"StatusBar"].location != NSNotFound;
    if (bar && [v isKindOfClass:[UILabel class]]) {
        UILabel *l = (UILabel *)v;
        NSString *t = objc_getAssociatedObject(l, kLDTimeText) ?: l.text;
        LDDiagSeen(l, l.text);
        if (objc_getAssociatedObject(l, kLDTimeText)) LDApply(l);
        else if (LDLooksLikeTime(t) && LDIsStatusBarLabel(l)) LDCheck(l, t);
    }
    for (UIView *s in v.subviews) LDScanView(s, bar, depth + 1);
}

// Finds the clock even when its text was set before we were loaded.
static void LDScanAll(void) {
    NSArray *wins = nil;
    if ([UIWindow respondsToSelector:@selector(allWindowsIncludingInternalWindows:onlyVisibleWindows:)])
        wins = [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:NO];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    if (!wins) wins = [UIApplication sharedApplication].windows;
#pragma clang diagnostic pop
    for (UIWindow *w in wins) LDScanView(w, NO, 0);
    if (gIsSB) { gDiag[@"windows"] = @(wins.count); LDDiagWrite(); }
}

static void LDRefreshAll(void) {
    for (UILabel *v in gTimeViews.allObjects) LDApply(v);
    LDScanAll();
}

static void LDPrefsChanged(CFNotificationCenterRef c, void *o, CFStringRef n, const void *obj, CFDictionaryRef u) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (gIsSB) LDSyncSharedFile();
        gPrefs = LDReadPrefs();
        LDRefreshAll();
    });
}

%hook UILabel
- (void)setText:(NSString *)text {
    %orig;
    if (!gApplying && (LDLooksLikeTime(text) || objc_getAssociatedObject(self, kLDTimeText))) LDCheck(self, text);
}
- (void)setAttributedText:(NSAttributedString *)text {
    %orig;
    if (!gApplying && (LDLooksLikeTime(text.string) || objc_getAssociatedObject(self, kLDTimeText))) LDCheck(self, text.string);
}
- (CGSize)intrinsicContentSize {
    CGSize s = %orig;
    if (self.numberOfLines == 2 && objc_getAssociatedObject(self, kLDTimeText)) {
        CGSize fit = [self.attributedText boundingRectWithSize:CGSizeMake(CGFLOAT_MAX, CGFLOAT_MAX)
            options:NSStringDrawingUsesLineFragmentOrigin context:nil].size;
        s.width = MAX(s.width, ceil(fit.width));
        s.height = MAX(s.height, ceil(fit.height));
    }
    return s;
}
%end

%ctor {
    @autoreleasepool {
        gIsSB = [[NSBundle mainBundle].bundleIdentifier isEqualToString:@"com.apple.springboard"];
        gTimeViews = [NSHashTable weakObjectsHashTable];
        if (gIsSB) {
            gDiag = [NSMutableDictionary dictionaryWithDictionary:@{ @"loaded": [NSDate date], @"clockFound": @NO }];
            gSeen = [NSMutableArray array];
            LDSyncSharedFile();
        }
        gPrefs = LDReadPrefs();
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, LDPrefsChanged,
            CFSTR(LD_NOTIFY), NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
        %init;
        if (gIsSB) LDDiagWrite();

        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserverForName:UIApplicationSignificantTimeChangeNotification object:nil queue:[NSOperationQueue mainQueue]
            usingBlock:^(NSNotification *n) { LDRefreshAll(); }];
        [nc addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:[NSOperationQueue mainQueue]
            usingBlock:^(NSNotification *n) { gPrefs = LDReadPrefs(); LDRefreshAll(); }];
        dispatch_async(dispatch_get_main_queue(), ^{
            [NSTimer scheduledTimerWithTimeInterval:(gIsSB ? 20.0 : 60.0) repeats:YES block:^(NSTimer *t) { LDScanAll(); }];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ LDScanAll(); });
        });
    }
}
