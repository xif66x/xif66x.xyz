#import "LDFormatter.h"
#include <roothide.h>

static NSString *LDSharedPath(void) {
    return jbroot(@"/var/mobile/Library/Preferences/com.xif66x.subdate.shared.plist");
}

static NSDictionary *LDReadCFPrefs(void);

void LDSyncSharedFile(void) {
    NSDictionary *d = LDReadCFPrefs();
    NSString *path = LDSharedPath();
    [[NSFileManager defaultManager] createDirectoryAtPath:[path stringByDeletingLastPathComponent] withIntermediateDirectories:YES attributes:nil error:nil];
    [d writeToFile:path atomically:YES];
}

NSDictionary *LDReadPrefs(void) {
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:LDSharedPath()];
    if (d.count) return d;
    return LDReadCFPrefs();
}

static NSDictionary *LDReadCFPrefs(void) {
    CFPreferencesAppSynchronize((__bridge CFStringRef)LD_DOMAIN);
    CFArrayRef keys = CFPreferencesCopyKeyList((__bridge CFStringRef)LD_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (!keys) return @{};
    CFDictionaryRef dict = CFPreferencesCopyMultiple(keys, (__bridge CFStringRef)LD_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFRelease(keys);
    if (!dict) return @{};
    return (__bridge_transfer NSDictionary *)dict;
}

BOOL LDDeviceIsArabic(void) {
    NSString *lang = [NSLocale preferredLanguages].firstObject ?: @"en";
    return [lang hasPrefix:@"ar"];
}

id LDPref(NSDictionary *prefs, NSString *key, id def) {
    id v = prefs[key];
    return v ?: def;
}

static BOOL LDBool(NSDictionary *p, NSString *k, BOOL d) { return [LDPref(p, k, @(d)) boolValue]; }
static NSInteger LDInt(NSDictionary *p, NSString *k, NSInteger d) { return [LDPref(p, k, @(d)) integerValue]; }

NSString *LDFormattedDate(NSDictionary *p, NSDate *date) {
    NSInteger calendarType = LDInt(p, @"calendarType", 0);   // 0 Gregorian, 1 Hijri (Umm al-Qura)
    BOOL showWeekday = LDBool(p, @"showWeekday", NO);
    BOOL showDay     = LDBool(p, @"showDay", YES);
    BOOL showMonth   = LDBool(p, @"showMonth", YES);
    BOOL showYear    = LDBool(p, @"showYear", NO);
    NSInteger monthStyle = LDInt(p, @"monthStyle", 0);       // 0 name, 1 number
    NSInteger dateLang   = LDInt(p, @"dateLanguage", 0);     // 0 device language, 1 Arabic, 2 English
    NSInteger language   = (dateLang == 0) ? (LDDeviceIsArabic() ? 0 : 1) : (dateLang == 1 ? 0 : 1); // 0 Arabic, 1 English
    BOOL shortWeekday    = LDBool(p, @"shortWeekday", NO);
    NSInteger digits     = LDInt(p, @"digits", 0);           // 0 Arabic-Indic, 1 Western (Arabic only)
    NSInteger offset     = LDInt(p, @"hijriOffset", 0);
    BOOL showSuffix      = LDBool(p, @"showSuffix", NO);

    if (!showWeekday && !showDay && !showMonth && !showYear) return @"";

    NSString *localeID;
    if (language == 1) localeID = @"en_US";
    else localeID = (digits == 1) ? @"ar_SA@numbers=latn" : @"ar_SA";
    NSLocale *locale = [NSLocale localeWithLocaleIdentifier:localeID];

    NSCalendar *cal = [NSCalendar calendarWithIdentifier:(calendarType == 1) ? NSCalendarIdentifierIslamicUmmAlQura : NSCalendarIdentifierGregorian];
    cal.locale = locale;

    NSDate *realDate = date;
    if (calendarType == 1 && offset != 0) {
        date = [date dateByAddingTimeInterval:(NSTimeInterval)offset * 86400.0];
    }

    NSDateFormatter *f = [NSDateFormatter new];
    f.locale = locale;
    f.calendar = cal;
    f.timeZone = [NSTimeZone localTimeZone];

    NSString *(^fmt)(NSString *) = ^NSString *(NSString *pattern) {
        f.dateFormat = pattern;
        return [f stringFromDate:date];
    };

    NSString *datePart = @"";
    if (monthStyle == 1 && showMonth) {
        // Numeric: day/month/year
        NSMutableArray *parts = [NSMutableArray array];
        if (showDay) [parts addObject:fmt(@"d")];
        [parts addObject:fmt(@"M")];
        if (showYear) [parts addObject:fmt(@"y")];
        datePart = [parts componentsJoinedByString:@"/"];
    } else {
        NSMutableArray *parts = [NSMutableArray array];
        if (showDay) [parts addObject:fmt(@"d")];
        if (showMonth) [parts addObject:fmt(@"MMMM")];
        if (showYear) [parts addObject:fmt(@"y")];
        datePart = [parts componentsJoinedByString:@" "];
    }

    if (showYear && showSuffix) {
        if (calendarType == 1) datePart = [datePart stringByAppendingString:(language == 1) ? @" AH" : @" هـ"];
        else datePart = [datePart stringByAppendingString:(language == 1) ? @"" : @" م"];
    }

    f.dateFormat = shortWeekday ? @"EEE" : @"EEEE";
    NSString *weekday = showWeekday ? [f stringFromDate:realDate] : nil;
    NSMutableArray *all = [NSMutableArray array];
    if (weekday.length) [all addObject:weekday];
    if (datePart.length) [all addObject:datePart];
    NSString *result = [all componentsJoinedByString:@"، "];
    if (language == 1) result = [all componentsJoinedByString:@", "];
    return result;
}
