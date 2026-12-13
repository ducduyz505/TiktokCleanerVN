#import <UIKit/UIKit.h>

// ============================================================================
// 1. DỌN DẸP TỆP RÁC (CACHES, TMP & GURD_CACHE)
// ============================================================================
static unsigned long long TTCRemovePathAndMeasure(NSString *path, NSFileManager *fm) {
    if (path.length == 0 || ![fm fileExistsAtPath:path]) return 0;

    unsigned long long total = 0;
    BOOL isDir = NO;
    [fm fileExistsAtPath:path isDirectory:&isDir];

    if (!isDir) {
        NSDictionary *attrs = [fm attributesOfItemAtPath:path error:nil];
        total += [attrs fileSize];
        return [fm removeItemAtPath:path error:nil] ? total : 0;
    }

    NSDirectoryEnumerator *enumerator = [fm enumeratorAtPath:path];
    for (NSString *sub in enumerator) {
        NSString *fullSub = [path stringByAppendingPathComponent:sub];
        NSDictionary *attrs = [fm attributesOfItemAtPath:fullSub error:nil];
        if (![attrs[NSFileType] isEqualToString:NSFileTypeDirectory]) {
            total += [attrs fileSize];
        }
    }

    NSArray<NSString *> *children = [fm contentsOfDirectoryAtPath:path error:nil];
    for (NSString *child in children) {
        [fm removeItemAtPath:[path stringByAppendingPathComponent:child] error:nil];
    }
    return total;
}

static NSString *TTCCleanJunkFiles(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *homeDir = NSHomeDirectory();
    NSString *cacheDir = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject ?: @"";
    NSString *tmpDir = NSTemporaryDirectory() ?: @"";

    NSArray<NSString *> *targets = @[
        cacheDir,
        tmpDir,
        [homeDir stringByAppendingPathComponent:@"Application/Gurd_cache"],
        [homeDir stringByAppendingPathComponent:@"Library/Application/Gurd_cache"],
        [cacheDir stringByAppendingPathComponent:@"Gurd_cache"],
        [cacheDir stringByAppendingPathComponent:@"Application/Gurd_cache"]
    ];

    unsigned long long freedBytes = 0;
    for (NSString *target in targets) {
        freedBytes += TTCRemovePathAndMeasure(target, fm);
    }

    double freedMB = (double)freedBytes / (1024.0 * 1024.0);
    return [NSString stringWithFormat:@"Đã dọn xong (kèm Gurd_cache): ~%.2f MB.", freedMB];
}

// ============================================================================
// 2. MÀN HÌNH DỌN TỆP RÁC
// ============================================================================
@interface TTCJunkViewController : UITableViewController
@end

@implementation TTCJunkViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"TikTokCleaner - Dọn rác";
    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Xong"
                                                                              style:UIBarButtonItemStyleDone
                                                                             target:self
                                                                             action:@selector(closeVC)];
}

- (void)closeVC {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return @"Gõ đúp 2 ngón tay vào màn hình bất kỳ để mở lại bảng này.";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"TTCJunkCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"TTCJunkCell"];
    }
    cell.textLabel.text = @"Dọn dẹp tệp rác";
    cell.detailTextLabel.text = @"Xóa Caches, tmp và Gurd_cache";
    cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSString *msg = TTCCleanJunkFiles();
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Dọn dẹp tệp rác"
                                                                message:msg
                                                         preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
}

@end

// ============================================================================
// 3. MỞ BẢNG BẰNG GÕ ĐÚP 2 NGÓN TAY
// ============================================================================
static UIViewController *TTCFindTopVC(void) {
    UIWindow *win = nil;
    for (UIWindowScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]] && scene.activationState == UISceneActivationStateForegroundActive) {
            for (UIWindow *w in scene.windows) {
                if (w.isKeyWindow) { win = w; break; }
            }
            if (!win && scene.windows.count > 0) win = scene.windows.firstObject;
        }
    }
    if (!win) win = [UIApplication sharedApplication].windows.firstObject;

    UIViewController *vc = win.rootViewController;
    while (vc.presentedViewController) {
        vc = vc.presentedViewController;
    }
    if ([vc isKindOfClass:[UITabBarController class]]) {
        vc = ((UITabBarController *)vc).selectedViewController ?: vc;
    }
    if ([vc isKindOfClass:[UINavigationController class]]) {
        vc = ((UINavigationController *)vc).visibleViewController ?: vc;
    }
    return vc;
}

@interface TTCJunkOpener : NSObject
+ (instancetype)shared;
- (void)presentJunkMenu;
- (void)bindGestureToWindow:(UIWindow *)win;
- (void)bindAllWindows;
@end

@implementation TTCJunkOpener

+ (instancetype)shared {
    static TTCJunkOpener *inst = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        inst = [[TTCJunkOpener alloc] init];
    });
    return inst;
}

- (void)bindGestureToWindow:(UIWindow *)win {
    if (!win) return;
    for (UIGestureRecognizer *g in win.gestureRecognizers) {
        if ([g.name isEqualToString:@"TTC_Junk2FingerTap"]) return;
    }
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onTap:)];
    tap.numberOfTouchesRequired = 2;
    tap.numberOfTapsRequired = 2;
    tap.cancelsTouchesInView = NO;
    tap.name = @"TTC_Junk2FingerTap";
    [win addGestureRecognizer:tap];
}

- (void)bindAllWindows {
    for (UIWindowScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            for (UIWindow *w in scene.windows) {
                [self bindGestureToWindow:w];
            }
        }
    }
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        [self bindGestureToWindow:w];
    }
}

- (void)onTap:(UITapGestureRecognizer *)tap {
    if (tap.state == UIGestureRecognizerStateRecognized) {
        [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
        [self presentJunkMenu];
    }
}

- (void)presentJunkMenu {
    UIViewController *top = TTCFindTopVC();
    if (!top || [top isKindOfClass:[TTCJunkViewController class]]) return;

    TTCJunkViewController *vc = [[TTCJunkViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    [top presentViewController:nav animated:YES completion:nil];
}

@end

%hook UIWindow
- (void)makeKeyAndVisible {
    %orig;
    [[TTCJunkOpener shared] bindGestureToWindow:self];
}
%end

%ctor {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [[TTCJunkOpener shared] bindAllWindows];
    });
}