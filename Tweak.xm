#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>

// Cấu hình thông tin & ngưỡng dọn dẹp
#define AUTHOR_NAME @"SGolden 9999 Azure"
#define AUTO_CLEAN_THRESHOLD_BYTES (500ULL * 1024ULL * 1024ULL)
#define kAutoCleanEnabledKey @"TTCleaner_AutoCleanEnabled"

@interface TikTokCleanerMenuView : UIView
@property (nonatomic, copy) void (^onCleanTapped)(void);
@property (nonatomic, copy) void (^onRestartTapped)(void);
@property (nonatomic, copy) void (^onDismissTapped)(void);
- (instancetype)initWithFrame:(CGRect)frame
                    totalSize:(unsigned long long)totalBytes
                   cachesSize:(unsigned long long)cachesBytes
                     gurdSize:(unsigned long long)gurdBytes
                      tmpSize:(unsigned long long)tmpBytes;
@end

@implementation TikTokCleanerMenuView {
    UIView *_cardView;
    UILabel *_sizeLabel;
    UILabel *_detailLabel;
}

- (instancetype)initWithFrame:(CGRect)frame
                    totalSize:(unsigned long long)totalBytes
                   cachesSize:(unsigned long long)cachesBytes
                     gurdSize:(unsigned long long)gurdBytes
                      tmpSize:(unsigned long long)tmpBytes {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.55];
        
        // Chạm ra ngoài vùng menu để đóng
        UITapGestureRecognizer *bgTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismissSelf)];
        [self addGestureRecognizer:bgTap];

        // Khung Card chính giữa màn hình
        CGFloat cardWidth = MIN(frame.size.width - 48.0, 340.0);
        CGFloat cardHeight = 335.0;
        _cardView = [[UIView alloc] initWithFrame:CGRectMake((frame.size.width - cardWidth) / 2.0,
                                                             (frame.size.height - cardHeight) / 2.0,
                                                             cardWidth,
                                                             cardHeight)];
        _cardView.backgroundColor = [UIColor secondarySystemBackgroundColor];
        _cardView.layer.cornerRadius = 22.0;
        _cardView.layer.shadowColor = [UIColor blackColor].CGColor;
        _cardView.layer.shadowOpacity = 0.25;
        _cardView.layer.shadowRadius = 16.0;
        _cardView.layer.shadowOffset = CGSizeMake(0, 8);
        [self addSubview:_cardView];

        // Chặn sự kiện chạm xuyên qua card
        UITapGestureRecognizer *cardTap = [[UITapGestureRecognizer alloc] initWithTarget:nil action:nil];
        [_cardView addGestureRecognizer:cardTap];

        // 1. Tiêu đề Menu
        UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 18, cardWidth - 40, 26)];
        titleLabel.text = @"🧹 TikTok Cleaner";
        titleLabel.font = [UIFont systemFontOfSize:20.0 weight:UIFontWeightBold];
        titleLabel.textAlignment = NSTextAlignmentCenter;
        titleLabel.textColor = [UIColor labelColor];
        [_cardView addSubview:titleLabel];

        // 2. Khung hiển thị dung lượng rác
        UIView *infoBox = [[UIView alloc] initWithFrame:CGRectMake(18, 54, cardWidth - 36, 86)];
        infoBox.backgroundColor = [UIColor tertiarySystemBackgroundColor];
        infoBox.layer.cornerRadius = 14.0;
        [_cardView addSubview:infoBox];

        double totalMB = (double)totalBytes / (1024.0 * 1024.0);
        double cachesMB = (double)cachesBytes / (1024.0 * 1024.0);
        double gurdMB = (double)gurdBytes / (1024.0 * 1024.0);
        double tmpMB = (double)tmpBytes / (1024.0 * 1024.0);

        _sizeLabel = [[UILabel alloc] initWithFrame:CGRectMake(12, 10, infoBox.frame.size.width - 24, 28)];
        _sizeLabel.text = [NSString stringWithFormat:@"Tổng rác: %.2f MB", totalMB];
        _sizeLabel.font = [UIFont systemFontOfSize:18.0 weight:UIFontWeightHeavy];
        _sizeLabel.textColor = (totalMB > 500.0) ? [UIColor systemRedColor] : [UIColor systemBlueColor];
        _sizeLabel.textAlignment = NSTextAlignmentCenter;
        [infoBox addSubview:_sizeLabel];

        _detailLabel = [[UILabel alloc] initWithFrame:CGRectMake(12, 40, infoBox.frame.size.width - 24, 38)];
        _detailLabel.text = [NSString stringWithFormat:@"Caches: %.1f MB  •  Gurd: %.1f MB\ntmp: %.1f MB (Giữ nguyên tài khoản)", cachesMB, gurdMB, tmpMB];
        _detailLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightMedium];
        _detailLabel.textColor = [UIColor secondaryLabelColor];
        _detailLabel.numberOfLines = 2;
        _detailLabel.textAlignment = NSTextAlignmentCenter;
        [infoBox addSubview:_detailLabel];

        // 3. Hàng công tắc Tự động dọn > 500MB
        UILabel *autoLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 152, cardWidth - 95, 30)];
        autoLabel.text = @"Tự động dọn (> 500 MB)";
        autoLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightSemibold];
        autoLabel.textColor = [UIColor labelColor];
        [_cardView addSubview:autoLabel];

        UISwitch *autoSwitch = [[UISwitch alloc] initWithFrame:CGRectMake(cardWidth - 70, 151, 51, 31)];
        BOOL isAutoOn = [[NSUserDefaults standardUserDefaults] objectForKey:kAutoCleanEnabledKey] ? [[NSUserDefaults standardUserDefaults] boolForKey:kAutoCleanEnabledKey] : YES;
        autoSwitch.on = isAutoOn;
        [autoSwitch addTarget:self action:@selector(toggleAutoClean:) forControlEvents:UIControlEventValueChanged];
        [_cardView addSubview:autoSwitch];

        // 4. Nút Dọn dẹp ngay
        UIButton *cleanBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        cleanBtn.frame = CGRectMake(18, 194, cardWidth - 36, 42);
        cleanBtn.backgroundColor = [UIColor systemRedColor];
        [cleanBtn setTitle:@"Dọn dẹp tệp tin rác ngay" forState:UIControlStateNormal];
        [cleanBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        cleanBtn.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightBold];
        cleanBtn.layer.cornerRadius = 12.0;
        [cleanBtn addTarget:self action:@selector(cleanBtnPressed) forControlEvents:UIControlEventTouchUpInside];
        [_cardView addSubview:cleanBtn];

        // 5. Nút Khởi động lại App (Giải phóng RAM)
        UIButton *restartBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        restartBtn.frame = CGRectMake(18, 244, cardWidth - 36, 40);
        restartBtn.backgroundColor = [UIColor systemGray5Color];
        [restartBtn setTitle:@"Thoát App để giải phóng RAM" forState:UIControlStateNormal];
        [restartBtn setTitleColor:[UIColor labelColor] forState:UIControlStateNormal];
        restartBtn.titleLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightSemibold];
        restartBtn.layer.cornerRadius = 12.0;
        [restartBtn addTarget:self action:@selector(restartBtnPressed) forControlEvents:UIControlEventTouchUpInside];
        [_cardView addSubview:restartBtn];

        // 6. Dòng ghi danh Tác giả ở chân Menu
        UILabel *authorLabel = [[UILabel alloc] initWithFrame:CGRectMake(18, 294, cardWidth - 36, 26)];
        authorLabel.text = [NSString stringWithFormat:@"Tác giả: %@", AUTHOR_NAME];
        authorLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
        authorLabel.textColor = [UIColor tertiaryLabelColor];
        authorLabel.textAlignment = NSTextAlignmentCenter;
        [_cardView addSubview:authorLabel];

        // Hiệu ứng bung menu mượt mà
        _cardView.transform = CGAffineTransformMakeScale(0.88, 0.88);
        self.alpha = 0.0;
        [UIView animateWithDuration:0.22 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
            self.alpha = 1.0;
            self->_cardView.transform = CGAffineTransformIdentity;
        } completion:nil];
    }
    return self;
}

- (void)toggleAutoClean:(UISwitch *)sender {
    [[NSUserDefaults standardUserDefaults] setBool:sender.isOn forKey:kAutoCleanEnabledKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (void)cleanBtnPressed {
    if (self.onCleanTapped) self.onCleanTapped();
    _sizeLabel.text = @"Tổng rác: 0.00 MB";
    _sizeLabel.textColor = [UIColor systemGreenColor];
    _detailLabel.text = @"Caches: 0.0 MB  •  Gurd: 0.0 MB\ntmp: 0.0 MB (Đã dọn sạch sẽ!)";
}

- (void)restartBtnPressed {
    if (self.onRestartTapped) self.onRestartTapped();
}

- (void)dismissSelf {
    [UIView animateWithDuration:0.18 animations:^{
        self.alpha = 0.0;
        self->_cardView.transform = CGAffineTransformMakeScale(0.92, 0.92);
    } completion:^(BOOL finished) {
        [self removeFromSuperview];
        if (self.onDismissTapped) self.onDismissTapped();
    }];
}

@end

@interface TikTokCleaner : NSObject
+ (instancetype)sharedInstance;
- (void)setupGesture;
- (void)checkAndAutoClean;
- (void)showCleanerMenu;
- (unsigned long long)sizeOfDirectory:(NSString *)dirPath;
- (void)cleanJunkFiles;
- (void)showToastBanner:(NSString *)message;
@end

@implementation TikTokCleaner

+ (instancetype)sharedInstance {
    static TikTokCleaner *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[TikTokCleaner alloc] init];
    });
    return instance;
}

- (NSString *)cachesPath {
    return [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) firstObject];
}

- (NSString *)tmpPath {
    return NSTemporaryDirectory();
}

- (NSString *)gurdCachePath {
    NSString *appSupportDir = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES) firstObject];
    return [appSupportDir stringByAppendingPathComponent:@"gurd_cache"];
}

- (NSArray<NSString *> *)junkDirectories {
    NSMutableArray *dirs = [NSMutableArray array];
    if ([self cachesPath]) [dirs addObject:[self cachesPath]];
    if ([self tmpPath]) [dirs addObject:[self tmpPath]];
    if ([self gurdCachePath]) [dirs addObject:[self gurdCachePath]];
    return dirs;
}

- (unsigned long long)sizeOfDirectory:(NSString *)dirPath {
    NSFileManager *fileManager = [NSFileManager defaultManager];
    if (!dirPath || ![fileManager fileExistsAtPath:dirPath]) return 0;

    unsigned long long totalSize = 0;
    NSDirectoryEnumerator *enumerator = [fileManager enumeratorAtPath:dirPath];
    NSString *file;
    while ((file = [enumerator nextObject])) {
        NSString *fullPath = [dirPath stringByAppendingPathComponent:file];
        NSDictionary *attrs = [fileManager attributesOfItemAtPath:fullPath error:nil];
        if ([attrs.fileType isEqualToString:NSFileTypeRegular]) {
            totalSize += [attrs fileSize];
        }
    }
    return totalSize;
}

- (void)cleanJunkFiles {
    NSFileManager *fileManager = [NSFileManager defaultManager];
    for (NSString *dirPath in [self junkDirectories]) {
        if (![fileManager fileExistsAtPath:dirPath]) continue;
        NSArray *contents = [fileManager contentsOfDirectoryAtPath:dirPath error:nil];
        for (NSString *item in contents) {
            NSString *fullPath = [dirPath stringByAppendingPathComponent:item];
            [fileManager removeItemAtPath:fullPath error:nil];
        }
    }
}

- (void)checkAndAutoClean {
    BOOL isAutoOn = [[NSUserDefaults standardUserDefaults] objectForKey:kAutoCleanEnabledKey] ? [[NSUserDefaults standardUserDefaults] boolForKey:kAutoCleanEnabledKey] : YES;
    if (!isAutoOn) return;

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        unsigned long long totalSize = [self sizeOfDirectory:[self cachesPath]] +
                                       [self sizeOfDirectory:[self tmpPath]] +
                                       [self sizeOfDirectory:[self gurdCachePath]];
        
        if (totalSize > AUTO_CLEAN_THRESHOLD_BYTES) {
            double freedMB = (double)totalSize / (1024.0 * 1024.0);
            [self cleanJunkFiles];
            
            dispatch_async(dispatch_get_main_queue(), ^{
                NSString *toastMsg = [NSString stringWithFormat:@"🧹 Đã tự động dọn %.1f MB rác!", freedMB];
                [self showToastBanner:toastMsg];
            });
        }
    });
}

- (void)showToastBanner:(NSString *)message {
    UIWindow *keyWindow = [self getKeyWindow];
    if (!keyWindow) return;

    UILabel *toastLabel = [[UILabel alloc] init];
    toastLabel.text = message;
    toastLabel.textColor = [UIColor whiteColor];
    toastLabel.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.85];
    toastLabel.font = [UIFont boldSystemFontOfSize:13.0];
    toastLabel.textAlignment = NSTextAlignmentCenter;
    toastLabel.layer.cornerRadius = 18.0;
    toastLabel.clipsToBounds = YES;
    toastLabel.alpha = 0.0;

    CGFloat topPadding = keyWindow.safeAreaInsets.top > 0 ? keyWindow.safeAreaInsets.top + 8 : 28.0;
    CGFloat width = MIN(keyWindow.bounds.size.width - 40, 310.0);
    toastLabel.frame = CGRectMake((keyWindow.bounds.size.width - width) / 2.0, topPadding, width, 36.0);

    [keyWindow addSubview:toastLabel];

    [UIView animateWithDuration:0.3 animations:^{
        toastLabel.alpha = 1.0;
    } completion:^(BOOL finished) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [UIView animateWithDuration:0.3 animations:^{
                toastLabel.alpha = 0.0;
            } completion:^(BOOL finished) {
                [toastLabel removeFromSuperview];
            }];
        });
    }];
}

- (void)setupGesture {
    UIWindow *keyWindow = [self getKeyWindow];
    if (!keyWindow) return;

    for (UIGestureRecognizer *gr in keyWindow.gestureRecognizers) {
        if ([gr.name isEqualToString:@"TikTokCleanerGesture"]) {
            return;
        }
    }

    UILongPressGestureRecognizer *twoFingerPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleGesture:)];
    twoFingerPress.name = @"TikTokCleanerGesture";
    twoFingerPress.numberOfTouchesRequired = 2;
    twoFingerPress.minimumPressDuration = 1.0;
    [keyWindow addGestureRecognizer:twoFingerPress];
}

- (void)handleGesture:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state == UIGestureRecognizerStateBegan) {
        UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
        [haptic impactOccurred];
        [self showCleanerMenu];
    }
}

- (UIWindow *)getKeyWindow {
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (scene.activationState == UISceneActivationStateForegroundActive && [scene isKindOfClass:[UIWindowScene class]]) {
            UIWindowScene *windowScene = (UIWindowScene *)scene;
            for (UIWindow *window in windowScene.windows) {
                if (window.isKeyWindow) {
                    return window;
                }
            }
        }
    }
    return nil;
}

- (void)showCleanerMenu {
    UIWindow *keyWindow = [self getKeyWindow];
    if (!keyWindow) return;

    // Tránh mở chồng nhiều menu cùng lúc
    for (UIView *subview in keyWindow.subviews) {
        if ([subview isKindOfClass:[TikTokCleanerMenuView class]]) {
            return;
        }
    }

    unsigned long long cachesBytes = [self sizeOfDirectory:[self cachesPath]];
    unsigned long long gurdBytes = [self sizeOfDirectory:[self gurdCachePath]];
    unsigned long long tmpBytes = [self sizeOfDirectory:[self tmpPath]];
    unsigned long long totalBytes = cachesBytes + gurdBytes + tmpBytes;

    TikTokCleanerMenuView *menuView = [[TikTokCleanerMenuView alloc] initWithFrame:keyWindow.bounds
                                                                         totalSize:totalBytes
                                                                        cachesSize:cachesBytes
                                                                          gurdSize:gurdBytes
                                                                           tmpSize:tmpBytes];
    menuView.onCleanTapped = ^{
        [self cleanJunkFiles];
        UIImpactFeedbackGenerator *successHaptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleHeavy];
        [successHaptic impactOccurred];
    };

    menuView.onRestartTapped = ^{
        exit(0);
    };

    [keyWindow addSubview:menuView];
}

@end

%ctor {
    %init;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        TikTokCleaner *cleaner = [TikTokCleaner sharedInstance];
        [cleaner setupGesture];
        [cleaner checkAndAutoClean];
    });
}