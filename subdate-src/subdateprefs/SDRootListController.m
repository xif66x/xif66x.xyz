#import <Foundation/Foundation.h>
#import <Preferences/PSSpecifier.h>
#import "SDRootListController.h"
#import "LDFormatter.h"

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

- (void)updatePreview {
    PSSpecifier *group = [self specifierForID:@"previewGroup"];
    if (!group) return;
    LDSyncSharedFile();
    NSString *text = LDFormattedDate(LDReadPrefs(), [NSDate date]);
    if (!text.length) text = [self L:@"NOTHING"];
    [group setProperty:text forKey:@"footerText"];
    [self reloadSpecifier:group animated:NO];
}

@end
