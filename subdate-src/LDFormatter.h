#import <Foundation/Foundation.h>

#define LD_DOMAIN @"com.xif66x.subdate"
#define LD_NOTIFY "com.xif66x.subdate/changed"

NSString *LDFormattedDate(NSDictionary *prefs, NSDate *date);
// Reads settings (shared file first, so sandboxed apps can read them too).
NSDictionary *LDReadPrefs(void);
// Copies cfprefsd settings to the shared file (call from unsandboxed processes).
void LDSyncSharedFile(void);
BOOL LDDeviceIsArabic(void);
id LDPref(NSDictionary *prefs, NSString *key, id def);
