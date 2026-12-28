#import <UIKit/UIKit.h>
#import <dlfcn.h>
// args: comma list of dylibs, "close" to press the close button
static UIView *findClose(UIView *v){ if([v isKindOfClass:UIButton.class]&&[v.accessibilityLabel isEqual:@"إغلاق"])return v; for(UIView*s in v.subviews){UIView*r=findClose(s);if(r)return r;} return nil; }
static NSArray *banners(void){ NSMutableArray*a=[NSMutableArray new]; for(UIScene*s in UIApplication.sharedApplication.connectedScenes) for(UIWindow*w in ((UIWindowScene*)s).windows) if([NSStringFromClass(w.class) hasPrefix:@"XWWindow_"]) [a addObject:w]; return a; }
@interface D : UIResponder<UIApplicationDelegate,UIWindowSceneDelegate> @property(strong) UIWindow*window; @end
@implementation D
- (BOOL)application:(UIApplication*)a didFinishLaunchingWithOptions:(NSDictionary*)o { return YES; }
- (UISceneConfiguration*)application:(UIApplication*)a configurationForConnectingSceneSession:(UISceneSession*)s options:(UISceneConnectionOptions*)o { UISceneConfiguration*c=[[UISceneConfiguration alloc]initWithName:nil sessionRole:s.role]; c.delegateClass=D.class; return c; }
- (void)scene:(UIScene*)s willConnectToSession:(UISceneSession*)x options:(UISceneConnectionOptions*)o {
  self.window=[[UIWindow alloc]initWithWindowScene:(UIWindowScene*)s]; UIViewController*v=[UIViewController new]; CAGradientLayer*g=[CAGradientLayer layer]; g.frame=UIScreen.mainScreen.bounds; g.colors=@[(id)UIColor.systemTealColor.CGColor,(id)UIColor.systemIndigoColor.CGColor]; [v.view.layer addSublayer:g]; self.window.rootViewController=v; [self.window makeKeyAndVisible];
  __block int t=0; [NSTimer scheduledTimerWithTimeInterval:1 repeats:YES block:^(NSTimer*m){ t++; NSArray*b=banners(); NSLog(@"HOST t=%d count=%lu [%@] key=%d",t,(unsigned long)b.count,[[b valueForKeyPath:@"class.description"] componentsJoinedByString:@" "],self.window.isKeyWindow);
    if(getenv("CLOSE")&&t%6==5&&b.count){ UIWindow*w=b[0]; UIButton*c=(id)findClose(w); CGPoint p=[c convertPoint:CGPointMake(22,22) toView:w]; NSLog(@"HOST hit=%d margin=%d",[w hitTest:p withEvent:nil]==c,[w hitTest:CGPointMake(3,3) withEvent:nil]==nil); [c sendActionsForControlEvents:UIControlEventTouchUpInside]; } }]; }
@end
int main(int c,char**v){ @autoreleasepool{ for(NSString*p in [@(getenv("DYLIBS")) componentsSeparatedByString:@","]) if(!dlopen(p.UTF8String,RTLD_NOW)) NSLog(@"HOST dlopen %s",dlerror()); return UIApplicationMain(c,v,nil,@"D"); } }
