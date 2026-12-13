#ifndef _LIBCPP_USING_IF_EXISTS
#define _LIBCPP_USING_IF_EXISTS
#endif

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

static NSString * const kTTVNEnabledKey      = @"TTVN_Enabled";
static NSString * const kTTVNNoAdsKey        = @"TTVN_NoAds";
static NSString * const kTTVNOledUIKey       = @"TTVN_OledUI";
static NSString * const kTTVNOledKeyboardKey = @"TTVN_OledKeyboard";
static NSString * const kTTVNHideClutterKey  = @"TTVN_HideClutter";
static NSString * const kTTVNStreakKey       = @"TTVN_StreakProtect";
static NSString * const kTTVNGhostKey        = @"TTVN_GhostMode";
static NSString * const kTTVNFontModeKey     = @"TTVN_FontMode";

static BOOL ttvnBoolPref(NSString *key, BOOL defaultValue) {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    id obj = [ud objectForKey:key];
    return obj ? [obj boolValue] : defaultValue;
}

static void ttvnSetBoolPref(NSString *key, BOOL value) {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    [ud setBool:value forKey:key];
    [ud synchronize];
}

static NSInteger ttvnFontMode(void) {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    id obj = [ud objectForKey:kTTVNFontModeKey];
    return obj ? [obj integerValue] : 0;
}

static void ttvnSetFontMode(NSInteger mode) {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    [ud setInteger:mode forKey:kTTVNFontModeKey];
    [ud synchronize];
}

static NSString *ttvnFontModeName(NSInteger mode) {
    switch (mode) {
        case 1: return @"Avenir Next";
        case 2: return @"Menlo";
        case 3: return @"System Rounded";
        default: return @"Mặc định";
    }
}

static BOOL ttvnIsAtLeastIOS(NSInteger major, NSInteger minor) {
    NSOperatingSystemVersion ver = { major, minor, 0 };
    return [[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:ver];
}

static UIWindow *ttvnKeyWindow(void) {
    if (ttvnIsAtLeastIOS(13, 0)) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (scene.activationState == UISceneActivationStateForegroundActive &&
                [scene isKindOfClass:[UIWindowScene class]]) {
                UIWindowScene *ws = (UIWindowScene *)scene;
                for (UIWindow *w in ws.windows) {
                    if (w.isKeyWindow) return w;
                }
                if (ws.windows.count > 0) return ws.windows.firstObject;
            }
        }
    }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    return [UIApplication sharedApplication].keyWindow;
#pragma clang diagnostic pop
}

static UIViewController *ttvnTopVC(void) {
    UIViewController *vc = ttvnKeyWindow().rootViewController;
    while (vc.presentedViewController) {
        vc = vc.presentedViewController;
    }
    return vc;
}

static void ttvnShowModal(NSString *title, NSString *message, BOOL canCopy) {
    UIViewController *host = ttvnTopVC();
    if (!host) return;

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    if (canCopy) {
        [alert addAction:[UIAlertAction actionWithTitle:@"Sao chép"
                                                  style:UIAlertActionStyleDefault
                                                handler:^(__unused UIAlertAction *a) {
            [UIPasteboard generalPasteboard].string = message ?: @"";
        }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"Đóng"
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];
    [host presentViewController:alert animated:YES completion:nil];
}

static UIFont *ttvnMapFont(UIFont *orig) {
    if (!ttvnBoolPref(kTTVNEnabledKey, YES)) return orig;
    NSInteger mode = ttvnFontMode();
    if (mode == 0 || !orig) return orig;

    CGFloat size = orig.pointSize > 0 ? orig.pointSize : 14.0f;
    if (mode == 1) {
        UIFont *f = [UIFont fontWithName:@"AvenirNext-Medium" size:size];
        return f ?: ([UIFont fontWithName:@"AvenirNext-Regular" size:size] ?: orig);
    } else if (mode == 2) {
        UIFont *f = [UIFont fontWithName:@"Menlo-Regular" size:size];
        return f ?: [UIFont monospacedSystemFontOfSize:size weight:UIFontWeightRegular];
    } else if (mode == 3) {
        if (ttvnIsAtLeastIOS(13, 0)) {
            UIFont *base = [UIFont systemFontOfSize:size weight:UIFontWeightRegular];
            UIFontDescriptor *desc = [base.fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignRounded];
            if (desc) return [UIFont fontWithDescriptor:desc size:size];
        }
        return orig;
    }
    return orig;
}

static unsigned long long ttvnPathSize(NSString *path, NSFileManager *fm) {
    if (!path || path.length == 0) return 0;
    BOOL isDir = NO;
    if (![fm fileExistsAtPath:path isDirectory:&isDir]) return 0;

    if (!isDir) {
        NSDictionary *attrs = [fm attributesOfItemAtPath:path error:nil];
        return [attrs[NSFileSize] unsignedLongLongValue];
    }

    unsigned long long total = 0;
    NSArray<NSString *> *rels = [fm subpathsAtPath:path];
    for (NSString *rel in rels) {
        NSString *full = [path stringByAppendingPathComponent:rel];
        NSDictionary *fAttrs = [fm attributesOfItemAtPath:full error:nil];
        if ([fAttrs[NSFileType] isEqualToString:NSFileTypeRegular]) {
            total += [fAttrs[NSFileSize] unsignedLongLongValue];
        }
    }
    return total;
}

static NSString *ttvnFormatBytes(unsigned long long bytes) {
    if (bytes < 1024) return [NSString stringWithFormat:@"%llu B", bytes];
    if (bytes < 1024ULL * 1024ULL) return [NSString stringWithFormat:@"%.1f KB", (double)bytes / 1024.0];
    if (bytes < 1024ULL * 1024ULL * 1024ULL) return [NSString stringWithFormat:@"%.2f MB", (double)bytes / (1024.0 * 1024.0)];
    return [NSString stringWithFormat:@"%.2f GB", (double)bytes / (1024.0 * 1024.0 * 1024.0)];
}

static NSArray<NSDictionary<NSString *, NSString *> *> *ttvnJunkTargets(void) {
    NSMutableArray<NSDictionary<NSString *, NSString *> *> *targets = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];

    void (^addTarget)(NSString *, NSString *) = ^(NSString *label, NSString *path) {
        if (path.length > 0 && ![seen containsObject:path]) {
            [seen addObject:path];
            [targets addObject:@{ @"label": label, @"path": path }];
        }
    };

    NSString *caches = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) firstObject];
    addTarget(@"Library/Caches", caches);
    addTarget(@"tmp", NSTemporaryDirectory());

    NSString *home = NSHomeDirectory();
    if (home.length > 0) {
        addTarget(@"tmp (sandbox)", [home stringByAppendingPathComponent:@"tmp"]);
    }
    return targets;
}

static void ttvnRunJunkCleaner(void) {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSFileManager *fm = [NSFileManager defaultManager];
        NSArray<NSDictionary<NSString *, NSString *> *> *targets = ttvnJunkTargets();

        unsigned long long totalBefore = 0;
        unsigned long long totalAfter = 0;
        NSUInteger totalDeleted = 0;
        NSMutableString *lines = [NSMutableString string];

        for (NSDictionary<NSString *, NSString *> *item in targets) {
            NSString *label = item[@"label"];
            NSString *dir = item[@"path"];
            BOOL isDir = NO;
            if (![fm fileExistsAtPath:dir isDirectory:&isDir] || !isDir) continue;

            unsigned long long before = ttvnPathSize(dir, fm);
            NSUInteger deleted = 0;

            for (NSString *entry in [fm contentsOfDirectoryAtPath:dir error:nil]) {
                NSString *full = [dir stringByAppendingPathComponent:entry];
                NSError *err = nil;
                if ([fm removeItemAtPath:full error:&err] && !err) {
                    deleted++;
                }
            }

            unsigned long long after = ttvnPathSize(dir, fm);
            unsigned long long freed = before > after ? (before - after) : 0;

            totalBefore += before;
            totalAfter += after;
            totalDeleted += deleted;

            [lines appendFormat:@"• %@: xóa %lu mục (-%@)\n",
             label, (unsigned long)deleted, ttvnFormatBytes(freed)];
        }

        unsigned long long totalFreed = totalBefore > totalAfter ? (totalBefore - totalAfter) : 0;
        NSString *report = [NSString stringWithFormat:
                            @"Đã xử lý %lu mục\nTrước dọn: %@\nSau dọn: %@\nGiải phóng: %@\n\n%@",
                            (unsigned long)totalDeleted,
                            ttvnFormatBytes(totalBefore),
                            ttvnFormatBytes(totalAfter),
                            ttvnFormatBytes(totalFreed),
                            lines];

        dispatch_async(dispatch_get_main_queue(), ^{
            ttvnShowModal(@"Dọn dẹp rác TikTok", report, NO);
        });
    });
}

static BOOL ttvnIsFilteredNoiseText(NSString *txt) {
    static NSSet<NSString *> *noise = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        noise = [NSSet setWithArray:@[
            @"Sponsored", @"Ad", @"Ads", @"Shop", @"TikTok Shop",
            @"Quảng cáo", @"Tài trợ", @"Đang tải...", @"Thử lại"
        ]];
    });
    return [noise containsObject:txt];
}

static void ttvnCollectScreenText(UIView *view, NSMutableArray<NSString *> *list, NSMutableSet<NSString *> *seen) {
    if (!view || view.hidden || view.alpha <= 0.01f) return;

    NSString *raw = nil;
    if ([view isKindOfClass:[UILabel class]]) {
        UILabel *lbl = (UILabel *)view;
        raw = lbl.text.length > 0 ? lbl.text : lbl.attributedText.string;
    } else if ([view isKindOfClass:[UITextView class]]) {
        UITextView *tv = (UITextView *)view;
        raw = tv.text.length > 0 ? tv.text : tv.attributedText.string;
    }

    NSString *trim = [raw stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trim.length >= 2 && !ttvnIsFilteredNoiseText(trim) && ![seen containsObject:trim]) {
        [seen addObject:trim];
        [list addObject:trim];
    }

    for (UIView *sub in view.subviews) {
        ttvnCollectScreenText(sub, list, seen);
    }
}

static NSURL *ttvnExtractURLFromCandidate(id obj) {
    if (!obj) return nil;
    if ([obj isKindOfClass:[NSURL class]]) {
        NSURL *u = (NSURL *)obj;
        if (u.scheme.length > 0 && u.host.length > 0) return u;
    } else if ([obj isKindOfClass:[NSString class]]) {
        NSString *s = (NSString *)obj;
        if ([s hasPrefix:@"http://"] || [s hasPrefix:@"https://"]) {
            return [NSURL URLWithString:s];
        }
    }
    return nil;
}

static NSURL *ttvnFindMediaURLInObject(id obj, NSMutableSet *visited) {
    if (!obj || [visited containsObject:@((uintptr_t)(__bridge void *)obj)]) return nil;
    [visited addObject:@((uintptr_t)(__bridge void *)obj)];

    NSURL *direct = ttvnExtractURLFromCandidate(obj);
    if (direct) {
        NSString *low = direct.absoluteString.lowercaseString;
        if ([low containsString:@".mp4"] || [low containsString:@".m4a"] ||
            [low containsString:@".mp3"] || [low containsString:@"video"] ||
            [low containsString:@"play"] || [low containsString:@"aweme"]) {
            return direct;
        }
    }

    NSArray<NSString *> *getters = @[
        @"URL", @"url", @"asset", @"urlAsset", @"currentItem", @"playerItem",
        @"player", @"playerController", @"videoPlayer", @"avPlayer"
    ];
    for (NSString *name in getters) {
        SEL sel = NSSelectorFromString(name);
        if ([obj respondsToSelector:sel]) {
            @try {
                id next = ((id (*)(id, SEL))objc_msgSend)(obj, sel);
                if (next && next != obj) {
                    NSURL *found = ttvnFindMediaURLInObject(next, visited);
                    if (found) return found;
                }
            } @catch (__unused NSException *ex) {
            }
        }
    }
    return nil;
}

static void ttvnCollectMediaURLs(UIView *view, NSMutableArray<NSURL *> *urls, NSMutableSet<NSString *> *seen) {
    if (!view) return;
    NSMutableSet *visited = [NSMutableSet set];
    NSURL *u = ttvnFindMediaURLInObject(view, visited);
    if (u && u.absoluteString.length > 0 && ![seen containsObject:u.absoluteString]) {
        [seen addObject:u.absoluteString];
        [urls addObject:u];
    }
    for (UIView *sub in view.subviews) {
        ttvnCollectMediaURLs(sub, urls, seen);
    }
}

static void ttvnShowVideoInfoAndCopy(void) {
    UIWindow *win = ttvnKeyWindow();
    if (!win) return;

    NSMutableArray<NSString *> *texts = [NSMutableArray array];
    NSMutableSet<NSString *> *seenTxt = [NSMutableSet set];
    ttvnCollectScreenText(win, texts, seenTxt);

    [texts sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        return [@(b.length) compare:@(a.length)];
    }];

    NSMutableArray<NSURL *> *urls = [NSMutableArray array];
    NSMutableSet<NSString *> *seenURL = [NSMutableSet set];
    ttvnCollectMediaURLs(win, urls, seenURL);

    NSMutableString *body = [NSMutableString string];
    [body appendFormat:@"• Luồng media tìm thấy: %lu\n", (unsigned long)urls.count];
    for (NSUInteger i = 0; i < MIN((NSUInteger)3, urls.count); i++) {
        [body appendFormat:@"  [%lu] %@\n", (unsigned long)(i + 1), urls[i].absoluteString];
    }

    NSUInteger count = MIN((NSUInteger)8, texts.count);
    [body appendFormat:@"\n• Nội dung / nhãn trên màn hình (%lu):\n", (unsigned long)count];
    for (NSUInteger i = 0; i < count; i++) {
        [body appendFormat:@"- %@\n", texts[i]];
    }

    ttvnShowModal(@"Chi tiết & thông tin video", body, YES);
}

static void ttvnDownloadMedia(BOOL audioOnly) {
    UIWindow *win = ttvnKeyWindow();
    NSMutableArray<NSURL *> *urls = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    ttvnCollectMediaURLs(win, urls, seen);

    NSURL *target = urls.firstObject;
    if (!target) {
        ttvnShowModal(audioOnly ? @"Tải MP3 / Âm thanh" : @"Tải video không QC",
                      @"Không tìm thấy URL luồng phát trực tiếp trên khung hiện tại. Bấm 'Sao chép & Chi tiết video' để kiểm tra dữ liệu đang hiển thị.",
                      NO);
        return;
    }

    NSString *ext = audioOnly ? @"m4a" : @"mp4";
    NSString *fileName = [NSString stringWithFormat:@"TTVN_%lld.%@",
                          (long long)([[NSDate date] timeIntervalSince1970] * 1000), ext];
    NSString *docDir = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    NSString *outPath = [docDir stringByAppendingPathComponent:fileName];

    NSURLSessionDownloadTask *task = [[NSURLSession sharedSession]
        downloadTaskWithURL:target
          completionHandler:^(NSURL * _Nullable location, NSURLResponse * _Nullable response, NSError * _Nullable error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error || !location) {
                ttvnShowModal(@"Tải xuống thất bại", error.localizedDescription ?: @"Không tải được dữ liệu media.", NO);
                return;
            }
            NSError *moveErr = nil;
            [[NSFileManager defaultManager] moveItemAtURL:location
                                                    toURL:[NSURL fileURLWithPath:outPath]
                                                    error:&moveErr];
            if (moveErr) {
                ttvnShowModal(@"Lỗi lưu file", moveErr.localizedDescription, NO);
                return;
            }
            ttvnShowModal(@"Đã lưu file",
                          [NSString stringWithFormat:@"Định dạng: %@\nĐường dẫn:\n%@", ext.uppercaseString, outPath],
                          YES);
        });
    }];
    [task resume];
}

static BOOL ttvnStringMatchesAny(NSString *str, NSArray<NSString *> *keywords) {
    if (str.length == 0) return NO;
    NSString *low = str.lowercaseString;
    for (NSString *kw in keywords) {
        if ([low containsString:kw.lowercaseString]) {
            return YES;
        }
    }
    return NO;
}

static BOOL ttvnViewHasClutterOrAdText(UIView *view, BOOL checkAds, BOOL checkClutter) {
    if (!view) return NO;

    NSArray<NSString *> *adWords = @[
        @"sponsored", @"quảng cáo", @"tài trợ", @"ad ", @" ads", @"promoted"
    ];
    NSArray<NSString *> *clutterWords = @[
        @"tiktok shop", @"shop", @"gợi ý", @"khám phá"
    ];

    if ([view isKindOfClass:[UILabel class]]) {
        NSString *t = ((UILabel *)view).text ?: ((UILabel *)view).attributedText.string;
        if (checkAds && ttvnStringMatchesAny(t, adWords)) return YES;
        if (checkClutter && ttvnStringMatchesAny(t, clutterWords)) return YES;
    } else if ([view isKindOfClass:[UIButton class]]) {
        NSString *bt = [((UIButton *)view) titleForState:UIControlStateNormal];
        if (checkAds && ttvnStringMatchesAny(bt, adWords)) return YES;
        if (checkClutter && ttvnStringMatchesAny(bt, clutterWords)) return YES;
    }

    for (UIView *sub in view.subviews) {
        if (ttvnViewHasClutterOrAdText(sub, checkAds, checkClutter)) {
            return YES;
        }
    }
    return NO;
}

static void ttvnSafeHookVoidSelectorIfExists(Class cls, SEL sel, IMP replacement) {
    if (!cls || !sel || !replacement) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (m) {
        method_setImplementation(m, replacement);
    }
}

static void ttvnInstallFeatureHooks(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSArray<NSString *> *ghostSelectors = @[
            @"sendReadReceipt",
            @"sendReadReceiptWithConversationId:",
            @"markMessageAsRead:",
            @"reportOnlineStatus:",
            @"sendTypingStatus:"
        ];
        for (NSString *selName in ghostSelectors) {
            SEL sel = NSSelectorFromString(selName);
            unsigned int count = 0;
            Class *classes = objc_copyClassList(&count);
            for (unsigned int i = 0; i < count; i++) {
                Class c = classes[i];
                if (class_getInstanceMethod(c, sel)) {
                    IMP blockImp = imp_implementationWithBlock(^(__unused id _self) {
                        if (ttvnBoolPref(kTTVNEnabledKey, YES) && ttvnBoolPref(kTTVNGhostKey, NO)) {
                            return;
                        }
                    });
                    ttvnSafeHookVoidSelectorIfExists(c, sel, blockImp);
                }
            }
            if (classes) free(classes);
        }

        NSArray<NSString *> *streakResetSelectors = @[
            @"resetStreak",
            @"clearStreak",
            @"expireStreak"
        ];
        for (NSString *selName in streakResetSelectors) {
            SEL sel = NSSelectorFromString(selName);
            unsigned int count = 0;
            Class *classes = objc_copyClassList(&count);
            for (unsigned int i = 0; i < count; i++) {
                Class c = classes[i];
                if (class_getInstanceMethod(c, sel)) {
                    IMP protectImp = imp_implementationWithBlock(^(__unused id _self) {
                        if (ttvnBoolPref(kTTVNEnabledKey, YES) && ttvnBoolPref(kTTVNStreakKey, YES)) {
                            return;
                        }
                    });
                    ttvnSafeHookVoidSelectorIfExists(c, sel, protectImp);
                }
            }
            if (classes) free(classes);
        }
    });
}

@interface TTVNControlViewController : UIViewController <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSArray<NSDictionary *> *sections;
@end

@implementation TTVNControlViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.04f green:0.04f blue:0.06f alpha:1.0f];
    [self reloadItems];
    [self buildLayout];
}

- (void)reloadItems {
    BOOL onMain   = ttvnBoolPref(kTTVNEnabledKey, YES);
    BOOL onNoAds  = ttvnBoolPref(kTTVNNoAdsKey, YES);
    BOOL onOledUI = ttvnBoolPref(kTTVNOledUIKey, NO);
    BOOL onOledKb = ttvnBoolPref(kTTVNOledKeyboardKey, NO);
    BOOL onHideCl = ttvnBoolPref(kTTVNHideClutterKey, NO);
    BOOL onStreak = ttvnBoolPref(kTTVNStreakKey, YES);
    BOOL onGhost  = ttvnBoolPref(kTTVNGhostKey, NO);
    NSString *fontName = ttvnFontModeName(ttvnFontMode());

    self.sections = @[
        @{
            @"title": @"MEDIA, THÔNG TIN & DỌN RÁC",
            @"rows": @[
                @{ @"id": @"dl_video", @"name": @"Tải video không quảng cáo", @"badge": @"MP4" },
                @{ @"id": @"dl_mp3",   @"name": @"Tải MP3 / Âm thanh",        @"badge": @"M4A" },
                @{ @"id": @"info",     @"name": @"Sao chép & Chi tiết video", @"badge": @"Copy" },
                @{ @"id": @"clean",    @"name": @"Dọn dẹp rác & cache",       @"badge": @"Dọn" }
            ]
        },
        @{
            @"title": @"TRẢI NGHIỆM, GIAO DIỆN & FONT",
            @"rows": @[
                @{ @"id": @"noads",   @"name": @"Loại bỏ quảng cáo", @"badge": onNoAds ? @"BẬT" : @"TẮT" },
                @{ @"id": @"oled_ui", @"name": @"Giao diện OLED đen thuần",  @"badge": onOledUI ? @"BẬT" : @"TẮT" },
                @{ @"id": @"oled_kb", @"name": @"Bàn phím OLED",         @"badge": onOledKb ? @"BẬT" : @"TẮT" },
                @{ @"id": @"clutter", @"name": @"Ẩn mục không liên quan",    @"badge": onHideCl ? @"ẨN" : @"HIỆN" },
                @{ @"id": @"font",    @"name": @"Custom Font chữ",           @"badge": fontName }
            ]
        },
        @{
            @"title": @"CHUỖI TƯƠNG TÁC & GHOST MODE",
            @"rows": @[
                @{ @"id": @"streak", @"name": @"Chuỗi TikTok & nhắn tin", @"badge": onStreak ? @"BẬT" : @"TẮT" },
                @{ @"id": @"ghost",  @"name": @"GhostMode",                 @"badge": onGhost ? @"BẬT" : @"TẮT" },
                @{ @"id": @"master", @"name": @"Công tắc tổng Dylib",       @"badge": onMain ? @"BẬT" : @"TẮT" }
            ]
        }
    ];
    [self.tableView reloadData];
}

- (void)buildLayout {
    UIView *topBar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 64)];
    topBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    topBar.backgroundColor = [UIColor colorWithRed:0.09f green:0.09f blue:0.13f alpha:1.0f];

    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(18, 18, self.view.bounds.size.width - 100, 28)];
    titleLbl.text = @"TikTok VN • Bảng Điều Khiển";
    titleLbl.textColor = [UIColor whiteColor];
    titleLbl.font = [UIFont boldSystemFontOfSize:17];
    [topBar addSubview:titleLbl];

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    closeBtn.frame = CGRectMake(self.view.bounds.size.width - 78, 18, 62, 28);
    closeBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    closeBtn.backgroundColor = [UIColor colorWithRed:0.95f green:0.22f blue:0.42f alpha:0.22f];
    closeBtn.layer.cornerRadius = 8.0f;
    closeBtn.tintColor = [UIColor colorWithRed:1.0f green:0.35f blue:0.55f alpha:1.0f];
    closeBtn.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    [closeBtn setTitle:@"Đóng" forState:UIControlStateNormal];
    [closeBtn addTarget:self action:@selector(closePanel) forControlEvents:UIControlEventTouchUpInside];
    [topBar addSubview:closeBtn];

    [self.view addSubview:topBar];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 64, self.view.bounds.size.width, self.view.bounds.size.height - 64)
                                                  style:UITableViewStyleInsetGrouped];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.separatorColor = [UIColor colorWithWhite:1.0f alpha:0.08f];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    [self.view addSubview:self.tableView];
}

- (void)closePanel {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.sections.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return self.sections[section][@"title"];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return [self.sections[section][@"rows"] count];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellId = @"TTVNCardCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:cellId];
        cell.backgroundColor = [UIColor colorWithRed:0.11f green:0.11f blue:0.15f alpha:1.0f];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.textColor = [UIColor whiteColor];
        cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightBold];
    }

    NSDictionary *row = self.sections[indexPath.section][@"rows"][indexPath.row];
    NSString *badge = row[@"badge"];
    cell.textLabel.text = row[@"name"];
    cell.detailTextLabel.text = badge;

    if ([badge isEqualToString:@"BẬT"] || [badge isEqualToString:@"ẨN"]) {
        cell.detailTextLabel.textColor = [UIColor colorWithRed:0.20f green:0.90f blue:0.55f alpha:1.0f];
    } else if ([badge isEqualToString:@"TẮT"] || [badge isEqualToString:@"HIỆN"]) {
        cell.detailTextLabel.textColor = [UIColor colorWithWhite:0.55f alpha:1.0f];
    } else {
        cell.detailTextLabel.textColor = [UIColor colorWithRed:0.25f green:0.82f blue:1.0f alpha:1.0f];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    NSString *rowId = self.sections[indexPath.section][@"rows"][indexPath.row][@"id"];

    if ([rowId isEqualToString:@"dl_video"]) {
        ttvnDownloadMedia(NO);
    } else if ([rowId isEqualToString:@"dl_mp3"]) {
        ttvnDownloadMedia(YES);
    } else if ([rowId isEqualToString:@"info"]) {
        ttvnShowVideoInfoAndCopy();
    } else if ([rowId isEqualToString:@"clean"]) {
        ttvnRunJunkCleaner();
    } else if ([rowId isEqualToString:@"noads"]) {
        ttvnSetBoolPref(kTTVNNoAdsKey, !ttvnBoolPref(kTTVNNoAdsKey, YES));
    } else if ([rowId isEqualToString:@"oled_ui"]) {
        ttvnSetBoolPref(kTTVNOledUIKey, !ttvnBoolPref(kTTVNOledUIKey, NO));
        [ttvnKeyWindow() setNeedsLayout];
    } else if ([rowId isEqualToString:@"oled_kb"]) {
        ttvnSetBoolPref(kTTVNOledKeyboardKey, !ttvnBoolPref(kTTVNOledKeyboardKey, NO));
    } else if ([rowId isEqualToString:@"clutter"]) {
        ttvnSetBoolPref(kTTVNHideClutterKey, !ttvnBoolPref(kTTVNHideClutterKey, NO));
    } else if ([rowId isEqualToString:@"streak"]) {
        ttvnSetBoolPref(kTTVNStreakKey, !ttvnBoolPref(kTTVNStreakKey, YES));
    } else if ([rowId isEqualToString:@"ghost"]) {
        ttvnSetBoolPref(kTTVNGhostKey, !ttvnBoolPref(kTTVNGhostKey, NO));
    } else if ([rowId isEqualToString:@"master"]) {
        ttvnSetBoolPref(kTTVNEnabledKey, !ttvnBoolPref(kTTVNEnabledKey, YES));
    } else if ([rowId isEqualToString:@"font"]) {
        NSInteger nextMode = (ttvnFontMode() + 1) % 4;
        ttvnSetFontMode(nextMode);
        [ttvnKeyWindow() setNeedsLayout];
    }

    [self reloadItems];
}

@end

@interface TTVNBridge : NSObject
+ (void)openControlPanel;
@end

@implementation TTVNBridge
+ (void)openControlPanel {
    UIViewController *host = ttvnTopVC();
    if (!host) return;
    TTVNControlViewController *panel = [[TTVNControlViewController alloc] init];
    if (ttvnIsAtLeastIOS(15, 0)) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunguarded-availability-new"
        panel.modalPresentationStyle = UIModalPresentationPageSheet;
#pragma clang diagnostic pop
    } else {
        panel.modalPresentationStyle = UIModalPresentationFormSheet;
    }
    [host presentViewController:panel animated:YES completion:nil];
}
@end

%hook UIView
- (void)layoutSubviews {
    %orig;
    if (!ttvnBoolPref(kTTVNEnabledKey, YES)) return;
    ttvnInstallFeatureHooks();

    BOOL noAds = ttvnBoolPref(kTTVNNoAdsKey, YES);
    BOOL hideClutter = ttvnBoolPref(kTTVNHideClutterKey, NO);

    if ((noAds || hideClutter) && self.bounds.size.height > 0 && self.bounds.size.height < 140) {
        if (ttvnViewHasClutterOrAdText(self, noAds, hideClutter)) {
            self.hidden = YES;
        }
    }
}

- (void)setBackgroundColor:(UIColor *)backgroundColor {
    if (ttvnBoolPref(kTTVNEnabledKey, YES) && ttvnBoolPref(kTTVNOledUIKey, NO) && backgroundColor) {
        CGFloat w = 0, a = 0;
        if ([backgroundColor getWhite:&w alpha:&a] && w > 0.85f && a > 0.5f) {
            %orig([UIColor blackColor]);
            return;
        }
    }
    %orig(backgroundColor);
}
%end

%hook UILabel
- (void)setFont:(UIFont *)font {
    %orig(ttvnMapFont(font));
}
%end

%hook UITextView
- (void)setFont:(UIFont *)font {
    %orig(ttvnMapFont(font));
}
- (void)layoutSubviews {
    %orig;
    if (ttvnBoolPref(kTTVNEnabledKey, YES) && ttvnBoolPref(kTTVNOledKeyboardKey, NO)) {
        self.keyboardAppearance = UIKeyboardAppearanceDark;
    }
}
%end

%hook UITextField
- (void)layoutSubviews {
    %orig;
    if (ttvnBoolPref(kTTVNEnabledKey, YES) && ttvnBoolPref(kTTVNOledKeyboardKey, NO)) {
        self.keyboardAppearance = UIKeyboardAppearanceDark;
    }
}
%end