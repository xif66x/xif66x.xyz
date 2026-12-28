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
  self.window=[[UIWindow alloc]initWithWindowScene:(UIWindowScene*)s]; UIViewController*v=[UIViewController new]; v.title=@"Settings"; UINavigationController*nav=[[UINavigationController alloc]initWithRootViewController:v]; CAGradientLayer*g=[CAGradientLayer layer]; g.frame=UIScreen.mainScreen.bounds; g.colors=@[(id)UIColor.systemTealColor.CGColor,(id)UIColor.systemIndigoColor.CGColor]; [v.view.layer addSublayer:g]; self.window.rootViewController=nav; [self.window makeKeyAndVisible];
  __block int t=0; [NSTimer scheduledTimerWithTimeInterval:1 repeats:YES block:^(NSTimer*m){ t++; NSArray*b=banners(); NSLog(@"HOST t=%d count=%lu [%@] key=%d",t,(unsigned long)b.count,[[b valueForKeyPath:@"class.description"] componentsJoinedByString:@" "],self.window.isKeyWindow);
    if(getenv("PAGES")){ NSArray*p=[@(getenv("PAGES")) componentsSeparatedByString:@","]; if(t%8==6&&t/8<p.count){ [nav popToRootViewControllerAnimated:NO]; NSBundle*k=[NSBundle bundleWithPath:p[t/8]]; NSLog(@"HOST open %@ %d",[p[t/8] lastPathComponent],[k load]); UIViewController*c=[k.principalClass new]; c.title=[[p[t/8] lastPathComponent] stringByDeletingPathExtension]; [nav pushViewController:c animated:YES]; } }
    if(getenv("CLOSE")&&t%6==5&&b.count&&!getenv("PAGES")){ UIWindow*w=b[0]; UIButton*c=(id)findClose(w); CGPoint p=[c convertPoint:CGPointMake(22,22) toView:w]; NSLog(@"HOST hit=%d margin=%d",[w hitTest:p withEvent:nil]==c,[w hitTest:CGPointMake(3,3) withEvent:nil]==nil); [c sendActionsForControlEvents:UIControlEventTouchUpInside]; } }]; }
@end
int main(int c,char**v){ @autoreleasepool{ for(NSString*p in [@(getenv("DYLIBS")) componentsSeparatedByString:@","]) if(!dlopen(p.UTF8String,RTLD_NOW)) NSLog(@"HOST dlopen %s",dlerror()); return UIApplicationMain(c,v,nil,@"D"); } }
