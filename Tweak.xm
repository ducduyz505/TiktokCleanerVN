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
    return @"Khởi động lại TikTok nếu thay đổi chưa áp dụng ngay.\nDự phòng: Chạm giữ 3 ngón tay vào màn hình bất kỳ.";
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
// 3. BỘ MỞ MENU & NHẬN DIỆN MÀN HÌNH CÀI ĐẶT TIKTOK
// ============================================================================
@interface TTCBridge : NSObject
+ (instancetype)shared;
- (void)openMenu;
- (void)attachThreeFingerGesture:(UIWindow *)window;
- (BOOL)isSettingsController:(id)obj;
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

- (void)attachThreeFingerGesture:(UIWindow *)window {
    if (!window) return;
    for (UIGestureRecognizer *g in window.gestureRecognizers) {
        if ([g.name isEqualToString:@"TTC_3Finger"]) return;
    }
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(onGesture:)];
    lp.numberOfTouchesRequired = 3;
    lp.minimumPressDuration = 0.6;
    lp.name = @"TTC_3Finger";
    [window addGestureRecognizer:lp];
}

- (void)onGesture:(UILongPressGestureRecognizer *)g {
    if (g.state == UIGestureRecognizerStateBegan) {
        [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
        [self openMenu];
    }
}

- (BOOL)isSettingsController:(id)obj {
    if (!obj) return NO;
    NSString *clsName = NSStringFromClass([obj class]);
    // Khớp các tên class màn hình Cài đặt của TikTok / Aweme qua các bản
    if ([clsName containsString:@"Setting"] && [clsName containsString:@"Controller"]) {
        return YES;
    }
    if ([obj isKindOfClass:[UIViewController class]]) {
        NSString *title = ((UIViewController *)obj).title ?: @"";
        if ([title containsString:@"Cài đặt"] || [title containsString:@"Settings"]) {
            return YES;
        }
    }
    return NO;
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
// 4. LOGOS HOOKS: GẮN DÒNG "TIKTOKCLEANER" TRONG CÀI ĐẶT TIKTOK
// ============================================================================
static const void *kTTCInjectedFlagKey = &kTTCInjectedFlagKey;

static BOOL TTCShouldInjectTableView(UITableView *tableView) {
    if (!tableView || ![tableView.dataSource isKindOfClass:[NSObject class]]) return NO;
    if ([objc_getAssociatedObject(tableView, kTTCInjectedFlagKey) boolValue]) return YES;

    id ds = tableView.dataSource;
    if ([[TTCBridge shared] isSettingsController:ds]) {
        objc_setAssociatedObject(tableView, kTTCInjectedFlagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return YES;
    }

    // Kiểm tra responder chain của tableView xem có nằm trong màn hình Cài đặt không
    UIResponder *resp = tableView.nextResponder;
    int depth = 0;
    while (resp && depth < 8) {
        if ([[TTCBridge shared] isSettingsController:resp]) {
            objc_setAssociatedObject(tableView, kTTCInjectedFlagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            return YES;
        }
        resp = resp.nextResponder;
        depth++;
    }
    return NO;
}

%hook UIWindow
- (void)makeKeyAndVisible {
    %orig;
    [[TTCBridge shared] attachThreeFingerGesture:self];
}
%end

%hook UITableView

- (NSInteger)numberOfSections {
    NSInteger origCount = %orig;
    return TTCShouldInjectTableView(self) ? (origCount + 1) : origCount;
}

- (NSInteger)numberOfRowsInSection:(NSInteger)section {
    if (!TTCShouldInjectTableView(self)) return %orig;
    if (section == 0) return 1;
    return %orig(section - 1);
}

@end

%hook UITableViewController

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    NSInteger origCount = %orig;
    return TTCShouldInjectTableView(tableView) ? (origCount + 1) : origCount;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (!TTCShouldInjectTableView(tableView)) return %orig;
    if (section == 0) return 1;
    return %orig(tableView, section - 1);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (!TTCShouldInjectTableView(tableView)) return %orig;
    if (indexPath.section == 0) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"TTCSettingRow"];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"TTCSettingRow"];
        }
        cell.textLabel.text = @"TikTokCleaner";
        cell.textLabel.font = [UIFont boldSystemFontOfSize:16];
        cell.detailTextLabel.text = @"Cài đặt Tweak";
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }
    NSIndexPath *shifted = [NSIndexPath indexPathForRow:indexPath.row inSection:indexPath.section - 1];
    return %orig(tableView, shifted);
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (!TTCShouldInjectTableView(tableView)) {
        %orig;
        return;
    }
    if (indexPath.section == 0) {
        [tableView deselectRowAtIndexPath:indexPath animated:YES];
        [[TTCBridge shared] openMenu];
        return;
    }
    NSIndexPath *shifted = [NSIndexPath indexPathForRow:indexPath.row inSection:indexPath.section - 1];
    %orig(tableView, shifted);
}

%end

// ============================================================================
// 5. HOOK CHỨC NĂNG CHÍNH CỦA TIKTOK
// ============================================================================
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