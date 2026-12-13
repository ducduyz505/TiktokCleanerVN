#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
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
// 2. TÌM TOP VIEW CONTROLLER & CỬA SỔ ĐANG HOẠT ĐỘNG
// ============================================================================
static UIWindow *TTCFindActiveWindow(void) {
    for (UIWindowScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]] && scene.activationState == UISceneActivationStateForegroundActive) {
            for (UIWindow *w in scene.windows) {
                if (w.isKeyWindow) return w;
            }
            if (scene.windows.count > 0) return scene.windows.firstObject;
        }
    }
    return [UIApplication sharedApplication].windows.firstObject;
}

static UIViewController *TTCFindTopVC(void) {
    UIWindow *win = TTCFindActiveWindow();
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

// ============================================================================
// 3. THỰC THI GIAO DIỆN SẠCH (CLEAN UI) & TỰ ĐỘNG LƯỚT VIDEO (AUTO SCROLL)
// ============================================================================
static const void *kTTCHiddenByCleanUIKey = &kTTCHiddenByCleanUIKey;

static BOOL TTCIsPlayerOrScrollContainer(UIView *v) {
    if ([v isKindOfClass:[UIScrollView class]]) return YES;
    NSString *cls = NSStringFromClass([v class]);
    if ([cls containsString:@"Player"] || [cls containsString:@"Video"] || [cls containsString:@"Feed"] || [cls containsString:@"Scroll"] || [cls containsString:@"Collection"] || [cls containsString:@"Table"]) {
        if (CGRectGetWidth(v.bounds) > 250 && CGRectGetHeight(v.bounds) > 400) {
            return YES;
        }
    }
    return NO;
}

static void TTCScanAndToggleCleanUIInView(UIView *root, BOOL cleanEnabled, int depth) {
    if (!root || depth > 10) return;

    for (UIView *sub in root.subviews) {
        NSString *cls = NSStringFromClass([sub class]);
        BOOL isCandidateOverlay = ([cls containsString:@"Button"] ||
                                   [cls containsString:@"Label"] ||
                                   [cls containsString:@"Interaction"] ||
                                   [cls containsString:@"Action"] ||
                                   [cls containsString:@"Badge"] ||
                                   [cls containsString:@"Search"] ||
                                   [cls containsString:@"Tag"]);

        // Không ẩn khung phát video lớn chính hoặc thanh tab dưới cùng
        BOOL isMainPlayer = TTCIsPlayerOrScrollContainer(sub);
        BOOL isTabBar = ([sub isKindOfClass:[UITabBar class]] || [cls containsString:@"TabBar"]);

        if (!isMainPlayer && !isTabBar && isCandidateOverlay) {
            if (cleanEnabled) {
                if (!sub.hidden && sub.alpha > 0.01) {
                    objc_setAssociatedObject(sub, kTTCHiddenByCleanUIKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                    sub.hidden = YES;
                }
            } else {
                if ([objc_getAssociatedObject(sub, kTTCHiddenByCleanUIKey) boolValue]) {
                    sub.hidden = NO;
                    objc_setAssociatedObject(sub, kTTCHiddenByCleanUIKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                }
            }
        }

        if (!isMainPlayer) {
            TTCScanAndToggleCleanUIInView(sub, cleanEnabled, depth + 1);
        }
    }
}

static void TTCApplyCleanUIState(void) {
    BOOL enabled = TTCGetBool(kTTCCleanUIKey, NO);
    UIWindow *win = TTCFindActiveWindow();
    if (!win) return;
    TTCScanAndToggleCleanUIInView(win, enabled, 0);
}

static UIScrollView *TTCFindMainFeedScrollViewInView(UIView *v, int depth) {
    if (!v || depth > 10) return nil;
    if ([v isKindOfClass:[UIScrollView class]]) {
        UIScrollView *sv = (UIScrollView *)v;
        if (CGRectGetHeight(sv.bounds) > 450 && sv.contentSize.height > CGRectGetHeight(sv.bounds) * 1.5) {
            return sv;
        }
    }
    for (UIView *sub in [v.subviews reverseObjectEnumerator]) {
        UIScrollView *found = TTCFindMainFeedScrollViewInView(sub, depth + 1);
        if (found) return found;
    }
    return nil;
}

static void TTCScrollToNextVideoIfEnabled(void) {
    if (!TTCGetBool(kTTCAutoScrollKey, NO)) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *win = TTCFindActiveWindow();
        UIScrollView *feed = TTCFindMainFeedScrollViewInView(win, 0);
        if (!feed) return;

        CGFloat pageH = CGRectGetHeight(feed.bounds);
        if (pageH <= 0) return;

        CGFloat nextY = feed.contentOffset.y + pageH;
        CGFloat maxY = MAX(0, feed.contentSize.height - pageH);
        if (nextY <= maxY + 5.0) {
            [feed setContentOffset:CGPointMake(feed.contentOffset.x, nextY) animated:YES];
        }
    });
}

@interface TTCPlaybackObserver : NSObject
+ (instancetype)shared;
- (void)startObserving;
- (void)handleVideoEnded:(NSNotification *)note;
@end

@implementation TTCPlaybackObserver

+ (instancetype)shared {
    static TTCPlaybackObserver *obs = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        obs = [[TTCPlaybackObserver alloc] init];
        [obs startObserving];
    });
    return obs;
}

- (void)startObserving {
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleVideoEnded:)
                                                 name:AVPlayerItemDidPlayToEndTimeNotification
                                               object:nil];
}

- (void)handleVideoEnded:(NSNotification *)note {
    TTCScrollToNextVideoIfEnabled();
}

@end

// ============================================================================
// 4. DỌN DẸP TỆP RÁC (CACHES, TMP & GURD_CACHE)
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
// 5. MÀN HÌNH CÀI ĐẶT TIKTOK CLEANER
// ============================================================================
@interface TTCSettingsViewController : UITableViewController
@property (nonatomic, strong) NSArray<NSDictionary *> *toggles;
@property (nonatomic, strong) NSArray<NSDictionary *> *actions;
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
    self.actions = @[
        @{@"title": @"Kiểm tra link video trong Clipboard", @"desc": @"Đọc link TikTok đang copy để xử lý tải"},
        @{@"title": @"Dọn dẹp tệp rác", @"desc": @"Xóa Caches, tmp và Gurd_cache để giải phóng bộ nhớ"},
        @{@"title": @"Khôi phục cài đặt mặc định", @"desc": @"Đưa toàn bộ công tắc về trạng thái chuẩn"}
    ];

    self.toggles = @[
        @{@"title": @"Chặn quảng cáo (No Ads)", @"desc": @"Ẩn/bỏ qua nội dung quảng cáo", @"key": kTTCNoAdsKey, @"def": @YES},
        @{@"title": @"Giao diện sạch (Clean UI)", @"desc": @"Ẩn/hiện lớp nút & nhãn phụ trên màn hình", @"key": kTTCCleanUIKey, @"def": @NO},
        @{@"title": @"Tải video không logo", @"desc": @"Cho phép tải video khi không bị chặn", @"key": kTTCDownloadKey, @"def": @YES},
        @{@"title": @"Tự động lướt video", @"desc": @"Tự chuyển clip tiếp theo khi phát xong", @"key": kTTCAutoScrollKey, @"def": @NO}
    ];
}

- (void)closeVC {
    [self dismissViewControllerAnimated:YES completion:^{
        TTCApplyCleanUIState();
    }];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return (section == 0) ? @"Thao tác nhanh" : @"Tùy chọn tính năng";
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (section == 0) ? self.actions.count : self.toggles.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"TTCCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"TTCCell"];
    }

    if (indexPath.section == 0) {
        NSDictionary *act = self.actions[indexPath.row];
        cell.textLabel.text = act[@"title"];
        cell.detailTextLabel.text = act[@"desc"];
        cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.accessoryView = nil;
    } else {
        NSDictionary *item = self.toggles[indexPath.row];
        cell.textLabel.text = item[@"title"];
        cell.detailTextLabel.text = item[@"desc"];
        cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.accessoryType = UITableViewCellAccessoryNone;

        UISwitch *sw = [[UISwitch alloc] init];
        sw.on = TTCGetBool(item[@"key"], [item[@"def"] boolValue]);
        sw.tag = indexPath.row;
        [sw addTarget:self action:@selector(toggleChanged:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section != 0) return;

    if (indexPath.row == 0) {
        NSString *copied = [UIPasteboard generalPasteboard].string ?: @"";
        NSString *msg = copied.length > 0 ? [NSString stringWithFormat:@"Đã đọc nội dung:\n%@", copied] : @"Clipboard hiện đang trống. Hãy sao chép link video trước.";
        UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Clipboard" message:msg preferredStyle:UIAlertControllerStyleAlert];
        [ac addAction:[UIAlertAction actionWithTitle:@"Đóng" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:ac animated:YES completion:nil];
    } else if (indexPath.row == 1) {
        NSString *resultMsg = TTCCleanJunkFiles();
        UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Dọn dẹp tệp rác" message:resultMsg preferredStyle:UIAlertControllerStyleAlert];
        [ac addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:ac animated:YES completion:nil];
    } else if (indexPath.row == 2) {
        TTCSetBool(kTTCNoAdsKey, YES);
        TTCSetBool(kTTCCleanUIKey, NO);
        TTCSetBool(kTTCDownloadKey, YES);
        TTCSetBool(kTTCAutoScrollKey, NO);
        TTCApplyCleanUIState();
        [self.tableView reloadData];
    }
}

- (void)toggleChanged:(UISwitch *)sender {
    NSDictionary *item = self.toggles[sender.tag];
    NSString *key = item[@"key"];
    TTCSetBool(key, sender.isOn);

    if ([key isEqualToString:kTTCCleanUIKey]) {
        TTCApplyCleanUIState();
    }
}

@end

// ============================================================================
// 6. BỘ MỞ MENU BẰNG GÕ ĐÚP 2 NGÓN TAY
// ============================================================================
@interface TTCOpener : NSObject
+ (instancetype)shared;
- (void)presentMenu;
- (void)bindGestureToWindow:(UIWindow *)win;
- (void)bindAllWindows;
@end

@implementation TTCOpener

+ (instancetype)shared {
    static TTCOpener *s = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        s = [[TTCOpener alloc] init];
    });
    return s;
}

- (void)bindGestureToWindow:(UIWindow *)win {
    if (!win) return;
    for (UIGestureRecognizer *g in win.gestureRecognizers) {
        if ([g.name isEqualToString:@"TTC_2FingerDoubleTap"]) return;
    }
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onTap:)];
    tap.numberOfTouchesRequired = 2;
    tap.numberOfTapsRequired = 2;
    tap.cancelsTouchesInView = NO;
    tap.name = @"TTC_2FingerDoubleTap";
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
        [self presentMenu];
    }
}

- (void)presentMenu {
    UIViewController *top = TTCFindTopVC();
    if (!top || [top isKindOfClass:[TTCSettingsViewController class]]) return;

    TTCSettingsViewController *vc = [[TTCSettingsViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    [top presentViewController:nav animated:YES completion:nil];
}

@end

// ============================================================================
// 7. LOGOS HOOKS
// ============================================================================
%hook UIWindow

- (void)makeKeyAndVisible {
    %orig;
    [[TTCOpener shared] bindGestureToWindow:self];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        TTCApplyCleanUIState();
    });
}

- (void)layoutSubviews {
    %orig;
    if (TTCGetBool(kTTCCleanUIKey, NO)) {
        TTCScanAndToggleCleanUIInView(self, YES, 0);
    }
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
    [TTCPlaybackObserver shared];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [[TTCOpener shared] bindAllWindows];
        TTCApplyCleanUIState();
    });
}