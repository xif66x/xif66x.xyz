#import <UIKit/UIKit.h>
@interface PAGE : UITableViewController
@end
@implementation PAGE
- (instancetype)init { return [super initWithStyle:UITableViewStyleInsetGrouped]; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return 6; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)i { UITableViewCell *c = [UITableViewCell new]; c.textLabel.text = @"Option"; c.accessoryView = [UISwitch new]; return c; }
@end
