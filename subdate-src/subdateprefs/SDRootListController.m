#import <Foundation/Foundation.h>
#import <Preferences/PSSpecifier.h>
#import "SDRootListController.h"
#import "LDFormatter.h"
#include <roothide.h>

@implementation SDRootListController

- (NSString *)L:(NSString *)key {
    if (![key isKindOfClass:[NSString class]]) return key;
    return [[NSBundle bundleForClass:[self class]] localizedStringForKey:key value:key table:@"Root"];
}

- (NSArray *)specifiers {
    if (!_specifiers) {
        NSMutableArray *specs = [[self loadSpecifiersFromPlistName:@"Root" target:self] mutableCopy];
        for (PSSpecifier *s in specs) {
            if (s.name) s.name = [self L:s.name];
            NSString *footer = [s propertyForKey:@"footerText"];
            if (footer) [s setProperty:[self L:footer] forKey:@"footerText"];
            NSDictionary *titles = s.titleDictionary;
            if (titles.count) {
                NSMutableDictionary *t = [NSMutableDictionary dictionary];
                for (id k in titles) t[k] = [self L:titles[k]];
                s.titleDictionary = t;
                s.shortTitleDictionary = t;
            }
        }
        _specifiers = specs;
    }
    return _specifiers;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"SubDate";
    [self updatePreview];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self updatePreview];
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    [super setPreferenceValue:value specifier:specifier];
    LDSyncSharedFile();
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFSTR(LD_NOTIFY), NULL, NULL, YES);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self updatePreview];
    });
}

- (void)updateStatus {
    PSSpecifier *group = [self specifierForID:@"statusGroup"];
    if (!group) return;
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:jbroot(@"/var/mobile/Library/Preferences/com.xif66x.subdate.status.plist")];
    NSMutableArray *lines = [NSMutableArray array];
    NSDateFormatter *f = [NSDateFormatter new];
    f.dateStyle = NSDateFormatterShortStyle; f.timeStyle = NSDateFormatterMediumStyle;
    if (!d) {
        [lines addObject:[self L:@"ST_NOT_LOADED"]];
    } else {
        if (d[@"loaded"]) [lines addObject:[NSString stringWithFormat:@"%@ %@", [self L:@"ST_LOADED"], [f stringFromDate:d[@"loaded"]]]];
        if ([d[@"clockFound"] boolValue]) [lines addObject:[NSString stringWithFormat:@"✅ %@: %@ → %@", [self L:@"ST_FOUND"], d[@"clockClass"] ?: @"?", d[@"lastDate"] ?: @""]];
        else [lines addObject:[NSString stringWithFormat:@"❌ %@", [self L:@"ST_NOT_FOUND"]]];
        [lines addObject:[NSString stringWithFormat:@"windows: %@ · updated %@", d[@"windows"] ?: @"?", d[@"updated"] ? [f stringFromDate:d[@"updated"]] : @"?"]];
        NSArray *seen = d[@"seen"];
        if (seen.count) {
            [lines addObject:[self L:@"ST_SEEN"]];
            for (NSString *x in seen) [lines addObject:[@"• " stringByAppendingString:x]];
        }
    }
    [group setProperty:[lines componentsJoinedByString:@"\n"] forKey:@"footerText"];
    [self reloadSpecifier:group animated:NO];
}

- (void)updatePreview {
    [self updateStatus];
    PSSpecifier *group = [self specifierForID:@"previewGroup"];
    if (!group) return;
    LDSyncSharedFile();
    NSString *text = LDFormattedDate(LDReadPrefs(), [NSDate date]);
    if (!text.length) text = [self L:@"NOTHING"];
    [group setProperty:text forKey:@"footerText"];
    [self reloadSpecifier:group animated:NO];
}

@end
