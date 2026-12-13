#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

// ============================================================================
// 1. LƯU CẤU HÌNH (NSUserDefaults)
// ============================================================================
static NSString * const kTTCNoAdsKey      = @"TTC_NoAds";
static NSString * const kTTCCleanUIKey    = @"TTC_CleanUI";
static NSString * const kTTCDownloadKey   = @"TTC_NoWatermarkDownload";
static NSString * const kTTCAutoScrollKey = @"TTC_AutoScroll";

static BOOL TTCGetBool(NSString *key, BOOL defaultValue) {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    return ([d objectForKey:key] == nil) ? defaultValue : [d boolForKey:key];
}

static void TTCSetBool(NSString *key, BOOL value) {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d setBool:value forKey:key];
    [d synchronize];
}

// ============================================================================
// 2. MÀN HÌNH CÀI ĐẶT TIKTOK CLEANER
// ============================================================================
@interface TTCSettingsViewController : UITableViewController
@property (nonatomic, strong) NSArray<NSDictionary *> *items;
@end

@implementation TTCSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"TikTokCleaner";
    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Xong"
                                                                              style:UIBarButtonItemStyleDone
                                                                             target:self
                                                                             action:@selector(closeVC)];
    self.items = @[
        @{@"title": @"Chặn quảng cáo (No Ads)", @"desc": @"Bỏ qua video tài trợ trên bảng tin", @"key": kTTCNoAdsKey, @"def": @YES},
        @{@"title": @"Giao diện sạch (Clean UI)", @"desc": @"Ẩn nút rối và thanh tìm kiếm thừa", @"key": kTTCCleanUIKey, @"def": @NO},
        @{@"title": @"Tải video không logo", @"desc": @"Mở khóa lưu video sạch watermark", @"key": kTTCDownloadKey, @"def": @YES},
        @{@"title": @"Tự động lướt video", @"desc": @"Tự chuyển clip tiếp theo khi phát xong", @"key": kTTCAutoScrollKey, @"def": @NO}
    ];
}

- (void)closeVC {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.items.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return @"Khởi động lại TikTok nếu thay đổi chưa áp dụng ngay.\nMẹo mở nhanh: Chạm giữ 3 ngón tay vào màn hình bất kỳ.";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"TTCCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"TTCCell"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    NSDictionary *item = self.items[indexPath.row];
    cell.textLabel.text = item[@"title"];
    cell.detailTextLabel.text = item[@"desc"];
    cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];

    UISwitch *sw = [[UISwitch alloc] init];
    sw.on = TTCGetBool(item[@"key"], [item[@"def"] boolValue]);
    sw.tag = indexPath.row;
    [sw addTarget:self action:@selector(toggleChanged:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = sw;
    return cell;
}

- (void)toggleChanged:(UISwitch *)sender {
    NSDictionary *item = self.items[sender.tag];
    TTCSetBool(item[@"key"], sender.isOn);
}

@end

// ============================================================================
// 3. BỘ MỞ MENU & CỬ CHỈ TRÊN MỌI CỬA SỔ
// ============================================================================
@interface TTCBridge : NSObject
+ (instancetype)shared;
- (void)openMenu;
- (void)attachGesturesToWindow:(UIWindow *)window;
- (void)scanAllWindows;
@end

@implementation TTCBridge

+ (instancetype)shared {
    static TTCBridge *inst = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        inst = [[TTCBridge alloc] init];
    });
    return inst;
}

- (void)attachGesturesToWindow:(UIWindow *)window {
    if (!window) return;
    BOOL has3Finger = NO;
    for (UIGestureRecognizer *g in window.gestureRecognizers) {
        if ([g.name isEqualToString:@"TTC_3FingerHold"]) has3Finger = YES;
    }
    if (!has3Finger) {
        UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(onGesture:)];
        lp.numberOfTouchesRequired = 3;
        lp.minimumPressDuration = 0.5;
        lp.cancelsTouchesInView = NO;
        lp.name = @"TTC_3FingerHold";
        [window addGestureRecognizer:lp];
    }
}

- (void)scanAllWindows {
    for (UIWindowScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            for (UIWindow *w in scene.windows) {
                [self attachGesturesToWindow:w];
            }
        }
    }
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        [self attachGesturesToWindow:w];
    }
}

- (void)onGesture:(UILongPressGestureRecognizer *)g {
    if (g.state == UIGestureRecognizerStateBegan) {
        [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
        [self openMenu];
    }
}

- (void)openMenu {
    UIWindow *win = nil;
    for (UIWindowScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (scene.activationState == UISceneActivationStateForegroundActive && [scene isKindOfClass:[UIWindowScene class]]) {
            for (UIWindow *w in scene.windows) {
                if (w.isKeyWindow) { win = w; break; }
            }
        }
    }
    if (!win && [UIApplication sharedApplication].windows.count > 0) {
        win = [UIApplication sharedApplication].windows.firstObject;
    }
    if (!win || !win.rootViewController) return;

    UIViewController *top = win.rootViewController;
    while (top.presentedViewController) {
        top = top.presentedViewController;
    }
    if ([top isKindOfClass:[UINavigationController class]]) {
        if ([((UINavigationController *)top).visibleViewController isKindOfClass:[TTCSettingsViewController class]]) return;
    }

    TTCSettingsViewController *vc = [[TTCSettingsViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    [top presentViewController:nav animated:YES completion:nil];
}

@end

// ============================================================================
// 4. LOGOS HOOKS: GẮN GESTURE & CHỨC NĂNG TIKTOK
// ============================================================================
%hook UIWindow

- (void)makeKeyAndVisible {
    %orig;
    [[TTCBridge shared] attachGesturesToWindow:self];
}

- (void)didAddSubview:(UIView *)subview {
    %orig;
    [[TTCBridge shared] attachGesturesToWindow:self];
}

%end

%hook AWEAwemeModel

- (BOOL)isAds {
    if (TTCGetBool(kTTCNoAdsKey, YES)) return NO;
    return %orig;
}

- (BOOL)preventDownload {
    if (TTCGetBool(kTTCDownloadKey, YES)) return NO;
    return %orig;
}

%end

%ctor {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [[TTCBridge shared] scanAllWindows];
    });
}