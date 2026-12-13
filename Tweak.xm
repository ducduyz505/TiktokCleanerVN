#import <UIKit/UIKit.h>

// ============================================================================
// 1. QUẢN LÝ LƯU TRỮ CẤU HÌNH (NSUserDefaults)
// ============================================================================
static NSString * const kTTCNoAdsKey      = @"TTC_NoAds";
static NSString * const kTTCCleanUIKey    = @"TTC_CleanUI";
static NSString * const kTTCDownloadKey   = @"TTC_NoWatermarkDownload";
static NSString * const kTTCAutoScrollKey = @"TTC_AutoScroll";

static BOOL TTCGetBool(NSString *key, BOOL defaultValue) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults objectForKey:key] == nil) return defaultValue;
    return [defaults boolForKey:key];
}

static void TTCSetBool(NSString *key, BOOL value) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setBool:value forKey:key];
    [defaults synchronize];
}

// ============================================================================
// 2. GIAO DIỆN MENU CÀI ĐẶT TIKTOK CLEANER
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
                                                                             action:@selector(closeMenu)];
    self.items = @[
        @{@"title": @"Chặn quảng cáo (No Ads)", @"desc": @"Bỏ qua video tài trợ trên bảng tin", @"key": kTTCNoAdsKey, @"def": @YES},
        @{@"title": @"Giao diện sạch (Clean UI)", @"desc": @"Ẩn nút rối và thanh tìm kiếm thừa", @"key": kTTCCleanUIKey, @"def": @NO},
        @{@"title": @"Tải video không logo", @"desc": @"Mở khóa lưu video sạch watermark", @"key": kTTCDownloadKey, @"def": @YES},
        @{@"title": @"Tự động lướt video", @"desc": @"Tự chuyển video tiếp theo khi phát xong", @"key": kTTCAutoScrollKey, @"def": @NO}
    ];
}

- (void)closeMenu {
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
    [sw addTarget:self action:@selector(onToggle:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = sw;
    return cell;
}

- (void)onToggle:(UISwitch *)sender {
    NSDictionary *item = self.items[sender.tag];
    TTCSetBool(item[@"key"], sender.isOn);
}

@end

// ============================================================================
// 3. TRÌNH ĐIỀU PHỐI MỞ MENU & CỬ CHỈ 3 NGÓN TAY
// ============================================================================
@interface TTCManager : NSObject
+ (instancetype)shared;
- (void)showMenu;
- (void)attachToWindow:(UIWindow *)window;
@end

@implementation TTCManager

+ (instancetype)shared {
    static TTCManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[TTCManager alloc] init];
    });
    return instance;
}

- (void)attachToWindow:(UIWindow *)window {
    if (!window) return;
    for (UIGestureRecognizer *g in window.gestureRecognizers) {
        if ([g.name isEqualToString:@"TTC_3FingerHold"]) return;
    }
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(onHold:)];
    longPressSetup:;
    lp.numberOfTouchesRequired = 3;
    lp.minimumPressDuration = 0.6;
    lp.name = @"TTC_3FingerHold";
    [window addGestureRecognizer:lp];
}

- (void)onHold:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state == UIGestureRecognizerStateBegan) {
        [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
        [self showMenu];
    }
}

- (void)showMenu {
    UIWindow *keyWindow = nil;
    for (UIWindowScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (scene.activationState == UISceneActivationStateForegroundActive && [scene isKindOfClass:[UIWindowScene class]]) {
            for (UIWindow *w in scene.windows) {
                if (w.isKeyWindow) { keyWindow = w; break; }
            }
        }
    }
    if (!keyWindow || !keyWindow.rootViewController) return;

    UIViewController *topVC = keyWindow.rootViewController;
    while (topVC.presentedViewController) {
        topVC = topVC.presentedViewController;
    }
    if ([topVC isKindOfClass:[UINavigationController class]]) {
        if ([((UINavigationController *)topVC).visibleViewController isKindOfClass:[TTCSettingsViewController class]]) return;
    }

    TTCSettingsViewController *vc = [[TTCSettingsViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    [topVC presentViewController:nav animated:YES completion:nil];
}

@end

// ============================================================================
// 4. LOGOS HOOKS (GẮN CỬ CHỈ, CHÈN MENU CÀI ĐẶT & CHỨC NĂNG TIKTOK)
// ============================================================================

// Gắn cử chỉ chạm giữ 3 ngón tay vào cửa sổ chính
%hook UIWindow
- (void)makeKeyAndVisible {
    %orig;
    [[TTCManager shared] attachToWindow:self];
}
%end

// Chèn mục TikTokCleaner lên đầu trang Cài đặt & quyền riêng tư của TikTok
%hook AWESettingBaseViewController

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return %orig + 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 1;
    return %orig(tableView, section - 1);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"TTCEntryCell"];
        cell.textLabel.text = @"TikTokCleaner";
        cell.textLabel.font = [UIFont boldSystemFontOfSize:16];
        cell.detailTextLabel.text = @"Mở cài đặt";
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }
    NSIndexPath *origPath = [NSIndexPath indexPathForRow:indexPath.row inSection:indexPath.section - 1];
    return %orig(tableView, origPath);
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        [tableView deselectRowAtIndexPath:indexPath animated:YES];
        [[TTCManager shared] showMenu];
        return;
    }
    NSIndexPath *origPath = [NSIndexPath indexPathForRow:indexPath.row inSection:indexPath.section - 1];
    %orig(tableView, origPath);
}

%end

// Chặn quảng cáo & Mở khóa tải video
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
