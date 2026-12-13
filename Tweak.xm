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
                                                 name:@"AVPlayerItemDidPlayToEndTimeNotification"
                                               object:nil];
}

- (void)handleVideoEnded:(NSNotification *)note {
    (void)note;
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
    NSFileManager *fm = [NSFile