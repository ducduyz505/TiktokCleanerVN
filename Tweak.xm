#import <UIKit/UIKit.h>

// ============================================================================
// 1. QUÉT & DỌN DẸP TỆP RÁC THEO TỪNG NHÁNH
// ============================================================================
static NSString *TTCGurdCachePath(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *home = NSHomeDirectory();
    NSString *p1 = [home stringByAppendingPathComponent:@"Library/Application Support/gurd_cache"];
    if ([fm fileExistsAtPath:p1]) return p1;
    NSString *p2 = [home stringByAppendingPathComponent:@"Application Support/gurd_cache"];
    return p2;
}

static unsigned long long TTCCalculatePathSize(NSString *path, NSFileManager *fm) {
    if (path.length == 0 || ![fm fileExistsAtPath:path]) return 0;

    BOOL isDir = NO;
    [fm fileExistsAtPath:path isDirectory:&isDir];
    if (!isDir) {
        NSDictionary *attrs = [fm attributesOfItemAtPath:path error:nil];
        return [attrs fileSize];
    }

    unsigned long long total = 0;
    NSDirectoryEnumerator *enumerator = [fm enumeratorAtPath:path];
    for (NSString *sub in enumerator) {
        NSString *fullSub = [path stringByAppendingPathComponent:sub];
        NSDictionary *attrs = [fm attributesOfItemAtPath:fullSub error:nil];
        if (![attrs[NSFileType] isEqualToString:NSFileTypeDirectory]) {
            total += [attrs fileSize];
        }
    }
    return total;
}

static unsigned long long TTCCleanPathContents(NSString *path, NSFileManager *fm) {
    if (path.length == 0 || ![fm fileExistsAtPath:path]) return 0;

    unsigned long long freed = TTCCalculatePathSize(path, fm);
    BOOL isDir = NO;
    [fm fileExistsAtPath:path isDirectory:&isDir];

    if (!isDir) {
        return [fm removeItemAtPath:path error:nil] ? freed : 0;
    }

    NSArray<NSString *> *children = [fm contentsOfDirectoryAtPath:path error:nil];
    for (NSString *child in children) {
        [fm removeItemAtPath:[path stringByAppendingPathComponent:child] error:nil];
    }
    return freed;
}

static double TTCBytesToMB(unsigned long long bytes) {
    return (double)bytes / (1024.0 * 1024.0);
}

// ============================================================================
// 2. VÒNG ĐO DUNG LƯỢNG GRADIENT (CYAN -> PINK)
// ============================================================================
@interface TTCRingGaugeView : UIView
@property (nonatomic, assign) CGFloat progress;
@property (nonatomic, strong) UILabel *sizeLabel;
@property (nonatomic, strong) UILabel *subLabel;
@property (nonatomic, strong) UIView *statusPill;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) CAShapeLayer *trackLayer;
@property (nonatomic, strong) CAShapeLayer *progressLayer;
@property (nonatomic, strong) CAGradientLayer *gradientLayer;
@end

@implementation TTCRingGaugeView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];

        _trackLayer = [CAShapeLayer layer];
        _trackLayer.fillColor = [UIColor clearColor].CGColor;
        _trackLayer.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.10].CGColor;
        _trackLayer.lineWidth = 11.0;
        [self.layer addSublayer:_trackLayer];

        _progressLayer = [CAShapeLayer layer];
        _progressLayer.fillColor = [UIColor clearColor].CGColor;
        _progressLayer.strokeColor = [UIColor whiteColor].CGColor;
        _progressLayer.lineWidth = 11.0;
        _progressLayer.lineCap = kCALineCapRound;
        _progressLayer.strokeStart = 0.0;
        _progressLayer.strokeEnd = 0.0;

        _gradientLayer = [CAGradientLayer layer];
        _gradientLayer.startPoint = CGPointMake(0.0, 0.2);
        _gradientLayer.endPoint = CGPointMake(1.0, 0.8);
        _gradientLayer.colors = @[
            (id)[UIColor colorWithRed:0.12 green:0.86 blue:0.96 alpha:1.0].CGColor,
            (id)[UIColor colorWithRed:0.45 green:0.55 blue:0.98 alpha:1.0].CGColor,
            (id)[UIColor colorWithRed:0.98 green:0.22 blue:0.48 alpha:1.0].CGColor
        ];
        _gradientLayer.mask = _progressLayer;
        [self.layer addSublayer:_gradientLayer];

        _sizeLabel = [[UILabel alloc] init];
        _sizeLabel.text = @"0.0 MB";
        _sizeLabel.textColor = [UIColor whiteColor];
        _sizeLabel.font = [UIFont systemFontOfSize:34 weight:UIFontWeightHeavy];
        _sizeLabel.textAlignment = NSTextAlignmentCenter;
        [self addSubview:_sizeLabel];

        _subLabel = [[UILabel alloc] init];
        _subLabel.text = @"TỆP RÁC CÓ THỂ DỌN";
        _subLabel.textColor = [UIColor colorWithWhite:0.78 alpha:1.0];
        _subLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
        _subLabel.textAlignment = NSTextAlignmentCenter;
        [self addSubview:_subLabel];

        _statusPill = [[UIView alloc] init];
        _statusPill.backgroundColor = [UIColor colorWithRed:0.25 green:0.10 blue:0.14 alpha:0.85];
        _statusPill.layer.cornerRadius = 11.0;
        _statusPill.layer.borderWidth = 1.0;
        _statusPill.layer.borderColor = [UIColor colorWithRed:0.98 green:0.25 blue:0.45 alpha:0.35].CGColor;
        [self addSubview:_statusPill];

        _statusLabel = [[UILabel alloc] init];
        _statusLabel.text = @"Tình trạng: Cần dọn dẹp";
        _statusLabel.textColor = [UIColor colorWithRed:1.0 green:0.36 blue:0.52 alpha:1.0];
        _statusLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
        _statusLabel.textAlignment = NSTextAlignmentCenter;
        [_statusPill addSubview:_statusLabel];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGPoint center = CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds));
    CGFloat radius = MIN(CGRectGetWidth(self.bounds), CGRectGetHeight(self.bounds)) * 0.5 - 14.0;
    if (radius < 20.0) radius = 20.0;

    UIBezierPath *path = [UIBezierPath bezierPathWithArcCenter:center
                                                        radius:radius
                                                    startAngle:-M_PI_2
                                                      endAngle:M_PI * 1.5
                                                     clockwise:YES];
    _trackLayer.frame = self.bounds;
    _trackLayer.path = path.CGPath;

    _gradientLayer.frame = self.bounds;
    _progressLayer.frame = self.bounds;
    _progressLayer.path = path.CGPath;

    _sizeLabel.frame = CGRectMake(12, center.y - 44, CGRectGetWidth(self.bounds) - 24, 40);
    _subLabel.frame = CGRectMake(12, center.y - 2, CGRectGetWidth(self.bounds) - 24, 16);
    _statusPill.frame = CGRectMake((CGRectGetWidth(self.bounds) - 156) * 0.5, center.y + 20, 156, 22);
    _statusLabel.frame = _statusPill.bounds;
}

- (void)setValueMB:(double)mb cleaned:(BOOL)cleaned {
    _sizeLabel.text = [NSString stringWithFormat:@"%.1f MB", mb];

    BOOL isClean = cleaned || mb < 0.1;
    if (isClean) {
        _progressLayer.strokeEnd = 0.0;
        _gradientLayer.hidden = YES;
        _statusLabel.text = @"Tình trạng: Đã sạch sẽ";
        _statusLabel.textColor = [UIColor colorWithRed:0.18 green:0.90 blue:0.72 alpha:1.0];
        _statusPill.backgroundColor = [UIColor colorWithRed:0.08 green:0.24 blue:0.20 alpha:0.85];
        _statusPill.layer.borderColor = [UIColor colorWithRed:0.18 green:0.90 blue:0.72 alpha:0.35].CGColor;
    } else {
        _gradientLayer.hidden = NO;
        CGFloat ratio = MIN(1.0, MAX(0.12, mb / 500.0));
        _progressLayer.strokeEnd = ratio;
        _statusLabel.text = @"Tình trạng: Cần dọn dẹp";
        _statusLabel.textColor = [UIColor colorWithRed:1.0 green:0.36 blue:0.52 alpha:1.0];
        _statusPill.backgroundColor = [UIColor colorWithRed:0.25 green:0.10 blue:0.14 alpha:0.85];
        _statusPill.layer.borderColor = [UIColor colorWithRed:0.98 green:0.25 blue:0.45 alpha:0.35].CGColor;
    }
}

@end

// ============================================================================
// 3. MÀN HÌNH CHÍNH TIKTOKCLEANER (DARK UI)
// ============================================================================
@interface TTCJunkCleanerViewController : UIViewController
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIView *grabberView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UIButton *doneButton;
@property (nonatomic, strong) TTCRingGaugeView *ringView;
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UILabel *cardHeaderLabel;
@property (nonatomic, strong) UILabel *cacheSizeLabel;
@property (nonatomic, strong) UILabel *tmpSizeLabel;
@property (nonatomic, strong) UILabel *gurdSizeLabel;
@property (nonatomic, strong) UIView *dividerView;
@property (nonatomic, strong) UILabel *totalSummaryLabel;
@property (nonatomic, strong) UIButton *cleanButton;
@property (nonatomic, strong) CAGradientLayer *cleanBtnGradient;
@property (nonatomic, strong) UILabel *hintUnderBtnLabel;
@property (nonatomic, strong) UIView *tipBoxView;
@property (nonatomic, strong) UILabel *tipLabel;
@property (nonatomic, strong) UILabel *footerLabel;
@end

@implementation TTCJunkCleanerViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.07 green:0.07 blue:0.09 alpha:1.0];

    _scrollView = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    _scrollView.alwaysBounceVertical = YES;
    [self.view addSubview:_scrollView];

    _grabberView = [[UIView alloc] init];
    _grabberView.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.22];
    _grabberView.layer.cornerRadius = 2.5;
    [_scrollView addSubview:_grabberView];

    _titleLabel = [[UILabel alloc] init];
    _titleLabel.text = @"🧹TikTokCleaner";
    _titleLabel.textColor = [UIColor whiteColor];
    _titleLabel.font = [UIFont systemFontOfSize:21 weight:UIFontWeightBold];
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    [_scrollView addSubview:_titleLabel];

    _subtitleLabel = [[UILabel alloc] init];
    _subtitleLabel.text = @"Bộ công cụ dọn dẹp tệp rác & tối ưu bộ nhớ";
    _subtitleLabel.textColor = [UIColor colorWithWhite:0.65 alpha:1.0];
    _subtitleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    _subtitleLabel.textAlignment = NSTextAlignmentCenter;
    [_scrollView addSubview:_subtitleLabel];

    _doneButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_doneButton setTitle:@"Xong" forState:UIControlStateNormal];
    [_doneButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _doneButton.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    _doneButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
    _doneButton.layer.cornerRadius = 17.0;
    [_doneButton addTarget:self action:@selector(closeVC) forControlEvents:UIControlEventTouchUpInside];
    [_scrollView addSubview:_doneButton];

    _ringView = [[TTCRingGaugeView alloc] init];
    [_scrollView addSubview:_ringView];

    _cardView = [[UIView alloc] init];
    _cardView.backgroundColor = [UIColor colorWithRed:0.12 green:0.12 blue:0.15 alpha:0.96];
    _cardView.layer.cornerRadius = 18.0;
    _cardView.layer.borderWidth = 1.0;
    _cardView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.08].CGColor;
    [_scrollView addSubview:_cardView];

    _cardHeaderLabel = [[UILabel alloc] init];
    _cardHeaderLabel.text = @"CHI TIẾT BỘ NHỚ TẠM";
    _cardHeaderLabel.textColor = [UIColor colorWithWhite:0.55 alpha:1.0];
    _cardHeaderLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold];
    [_cardView addSubview:_cardHeaderLabel];

    _cacheSizeLabel = [self makeRowInCard:_cardView
                                    yOffset:34
                                       icon:@"😒"
                                      title:@"Bộ nhớ đệm (Caches)"
                                   subtitle:@"Library/Caches, video cache"];

    _tmpSizeLabel = [self makeRowInCard:_cardView
                                  yOffset:92
                                     icon:@"🤡"
                                    title:@"Tệp tạm thời (tmp)"
                                 subtitle:@"Các tệp cache phiên bản"];

    _gurdSizeLabel = [self makeRowInCard:_cardView
                                   yOffset:150
                                      icon:@"🗂️"
                                     title:@"Gurd Cache (gurd_cache)"
                                  subtitle:@"Library/Application Support/gurd_cache"];

    _dividerView = [[UIView alloc] init];
    _dividerView.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
    [_cardView addSubview:_dividerView];

    _totalSummaryLabel = [[UILabel alloc] init];
    _totalSummaryLabel.text = @"Tổng cộng có thể giải phóng: ~0.0 MB";
    _totalSummaryLabel.textColor = [UIColor colorWithWhite:0.62 alpha:1.0];
    _totalSummaryLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    _totalSummaryLabel.textAlignment = NSTextAlignmentCenter;
    [_cardView addSubview:_totalSummaryLabel];

    _cleanButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [_cleanButton setTitle:@"🧹🔥 DỌN DẸP NGAY" forState:UIControlStateNormal];
    [_cleanButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _cleanButton.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightBold];
    _cleanButton.layer.cornerRadius = 24.0;
    _cleanButton.clipsToBounds = YES;

    _cleanBtnGradient = [CAGradientLayer layer];
    _cleanBtnGradient.startPoint = CGPointMake(0.0, 0.5);
    _cleanBtnGradient.endPoint = CGPointMake(1.0, 0.5);
    _cleanBtnGradient.colors = @[
        (id)[UIColor colorWithRed:0.96 green:0.24 blue:0.48 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.12 green:0.84 blue:0.95 alpha:1.0].CGColor
    ];
    [_cleanButton.layer insertSublayer:_cleanBtnGradient atIndex:0];
    [_cleanButton addTarget:self action:@selector(runCleanNow) forControlEvents:UIControlEventTouchUpInside];
    [_scrollView addSubview:_cleanButton];

    _hintUnderBtnLabel = [[UILabel alloc] init];
    _hintUnderBtnLabel.text = @"Giải phóng dung lượng để TikTok mượt mà hơn 😎😎";
    _hintUnderBtnLabel.textColor = [UIColor colorWithWhite:0.58 alpha:1.0];
    _hintUnderBtnLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightRegular];
    _hintUnderBtnLabel.textAlignment = NSTextAlignmentCenter;
    [_scrollView addSubview:_hintUnderBtnLabel];

    _tipBoxView = [[UIView alloc] init];
    _tipBoxView.backgroundColor = [UIColor colorWithRed:0.13 green:0.13 blue:0.17 alpha:0.95];
    _tipBoxView.layer.cornerRadius = 14.0;
    _tipBoxView.layer.borderWidth = 1.0;
    _tipBoxView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.07].CGColor;
    [_scrollView addSubview:_tipBoxView];

    _tipLabel = [[UILabel alloc] init];
    _tipLabel.text = @"💡 Mẹo mở nhanh: Chạm nút nổi 🧹 (hoặc nhấn giữ kính lúp 🔍) để mở bảng dọn rác.";
    _tipLabel.textColor = [UIColor colorWithWhite:0.75 alpha:1.0];
    _tipLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    _tipLabel.numberOfLines = 2;
    [_tipBoxView addSubview:_tipLabel];

    _footerLabel = [[UILabel alloc] init];
    _footerLabel.text = @"Dev by Đức Duy👑 • TikTokCleaner • Phiên bản 2.50.505";
    _footerLabel.textColor = [UIColor colorWithWhite:0.44 alpha:1.0];
    _footerLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
    _footerLabel.textAlignment = NSTextAlignmentCenter;
    [_scrollView addSubview:_footerLabel];

    [self refreshSizesWithCleanedFlag:NO];
}

- (UILabel *)makeRowInCard:(UIView *)card yOffset:(CGFloat)y icon:(NSString *)icon title:(NSString *)title subtitle:(NSString *)sub {
    UILabel *iconLbl = [[UILabel alloc] initWithFrame:CGRectMake(14, y + 4, 30, 30)];
    iconLbl.text = icon;
    iconLbl.font = [UIFont systemFontOfSize:20];
    iconLbl.textAlignment = NSTextAlignmentCenter;
    [card addSubview:iconLbl];

    UILabel *tLbl = [[UILabel alloc] initWithFrame:CGRectMake(50, y, 190, 20)];
    tLbl.text = title;
    tLbl.textColor = [UIColor whiteColor];
    tLbl.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    [card addSubview:tLbl];

    UILabel *sLbl = [[UILabel alloc] initWithFrame:CGRectMake(50, y + 20, 200, 16)];
    sLbl.text = sub;
    sLbl.textColor = [UIColor colorWithWhite:0.55 alpha:1.0];
    sLbl.font = [UIFont systemFontOfSize:11];
    [card addSubview:sLbl];

    UILabel *valLbl = [[UILabel alloc] initWithFrame:CGRectMake(0, y + 8, 100, 22)];
    valLbl.text = @"0.0 MB";
    valLbl.textColor = [UIColor whiteColor];
    valLbl.font = [UIFont systemFontOfSize:13 weight:UIFontWeightBold];
    valLbl.textAlignment = NSTextAlignmentRight;
    valLbl.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [card addSubview:valLbl];

    return valLbl;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    _scrollView.frame = self.view.bounds;

    CGFloat w = CGRectGetWidth(self.view.bounds);
    CGFloat margin = 16.0;
    CGFloat contentW = w - margin * 2.0;

    _grabberView.frame = CGRectMake((w - 36.0) * 0.5, 8.0, 36.0, 5.0);
    _titleLabel.frame = CGRectMake(70.0, 20.0, w - 140.0, 26.0);
    _subtitleLabel.frame = CGRectMake(20.0, 46.0, w - 40.0, 18.0);
    _doneButton.frame = CGRectMake(w - margin - 68.0, 22.0, 68.0, 34.0);

    CGFloat ringSize = 210.0;
    _ringView.frame = CGRectMake((w - ringSize) * 0.5, 74.0, ringSize, ringSize);

    CGFloat cardTop = CGRectGetMaxY(_ringView.frame) + 12.0;
    CGFloat cardH = 236.0;
    _cardView.frame = CGRectMake(margin, cardTop, contentW, cardH);
    _cardHeaderLabel.frame = CGRectMake(14.0, 12.0, contentW - 28.0, 16.0);
    _dividerView.frame = CGRectMake(14.0, cardH - 36.0, contentW - 28.0, 1.0);
    _totalSummaryLabel.frame = CGRectMake(14.0, cardH - 30.0, contentW - 28.0, 22.0);

    for (UIView *sub in _cardView.subviews) {
        if ([sub isKindOfClass:[UILabel class]] && sub != _cardHeaderLabel && sub != _totalSummaryLabel) {
            UILabel *l = (UILabel *)sub;
            if (l.textAlignment == NSTextAlignmentRight) {
                l.frame = CGRectMake(contentW - 114.0, CGRectGetMinY(l.frame), 100.0, 22.0);
            }
        }
    }

    CGFloat btnTop = CGRectGetMaxY(_cardView.frame) + 16.0;
    _cleanButton.frame = CGRectMake(margin, btnTop, contentW, 48.0);
    _cleanBtnGradient.frame = _cleanButton.bounds;

    _hintUnderBtnLabel.frame = CGRectMake(margin, CGRectGetMaxY(_cleanButton.frame) + 8.0, contentW, 16.0);

    CGFloat tipTop = CGRectGetMaxY(_hintUnderBtnLabel.frame) + 14.0;
    _tipBoxView.frame = CGRectMake(margin, tipTop, contentW, 50.0);
    _tipLabel.frame = CGRectMake(12.0, 6.0, contentW - 24.0, 38.0);

    _footerLabel.frame = CGRectMake(margin, CGRectGetMaxY(_tipBoxView.frame) + 12.0, contentW, 16.0);

    _scrollView.contentSize = CGSizeMake(w, CGRectGetMaxY(_footerLabel.frame) + 24.0);
}

- (void)refreshSizesWithCleanedFlag:(BOOL)cleaned {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *cacheDir = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject ?: @"";
    NSString *tmpDir = NSTemporaryDirectory() ?: @"";
    NSString *gurdDir = TTCGurdCachePath();

    double cacheMB = TTCBytesToMB(TTCCalculatePathSize(cacheDir, fm));
    double tmpMB = TTCBytesToMB(TTCCalculatePathSize(tmpDir, fm));
    double gurdMB = TTCBytesToMB(TTCCalculatePathSize(gurdDir, fm));
    double totalMB = cacheMB + tmpMB + gurdMB;

    _cacheSizeLabel.text = [NSString stringWithFormat:@"%.1f MB", cacheMB];
    _tmpSizeLabel.text = [NSString stringWithFormat:@"%.1f MB", tmpMB];
    _gurdSizeLabel.text = [NSString stringWithFormat:@"%.1f MB", gurdMB];
    _totalSummaryLabel.text = [NSString stringWithFormat:@"Tổng cộng có thể giải phóng: ~%.1f MB", totalMB];
    [_ringView setValueMB:totalMB cleaned:cleaned];
}

- (void)runCleanNow {
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];

    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *cacheDir = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject ?: @"";
    NSString *tmpDir = NSTemporaryDirectory() ?: @"";
    NSString *gurdDir = TTCGurdCachePath();

    unsigned long long freedBytes = 0;
    freedBytes += TTCCleanPathContents(cacheDir, fm);
    freedBytes += TTCCleanPathContents(tmpDir, fm);
    freedBytes += TTCCleanPathContents(gurdDir, fm);

    [self refreshSizesWithCleanedFlag:YES];

    NSString *msg = [NSString stringWithFormat:@"Đã giải phóng ~%.2f MB (Caches, tmp và gurd_cache).", TTCBytesToMB(freedBytes)];
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Hoàn tất dọn dẹp"
                                                                message:msg
                                                         preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)closeVC {
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end

// ============================================================================
// 4. NÚT NỔI TRỰC TIẾP & NHẤN GIỮ KÍNH LÚP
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
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    if (!win) win = [UIApplication sharedApplication].windows.firstObject;
#pragma clang diagnostic pop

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

@interface TTCJunkOpener : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, strong) UIButton *floatingBtn;
+ (instancetype)shared;
- (void)presentJunkMenu;
- (void)ensureFloatingButtonOnWindow:(UIWindow *)win;
- (void)bindLongPressToSearchViewsInView:(UIView *)root depth:(int)depth;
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

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    return YES;
}

- (void)attachLongPressIfNeededToView:(UIView *)v {
    if (!v || !v.userInteractionEnabled || v.hidden || v.alpha < 0.05) return;
    for (UIGestureRecognizer *g in v.gestureRecognizers) {
        if ([g.name isEqualToString:@"TTC_SearchLongPress"]) return;
    }
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(onLongPress:)];
    lp.minimumPressDuration = 0.5;
    lp.cancelsTouchesInView = NO;
    lp.delegate = self;
    lp.name = @"TTC_SearchLongPress";
    [v addGestureRecognizer:lp];
}

- (void)bindLongPressToSearchViewsInView:(UIView *)root depth:(int)depth {
    if (!root || depth > 16) return;

    NSString *cls = NSStringFromClass([root class]).lowercaseString ?: @"";
    NSString *accLabel = root.accessibilityLabel.lowercaseString ?: @"";
    NSString *accId = root.accessibilityIdentifier.lowercaseString ?: @"";

    BOOL matchesSearchName = ([cls containsString:@"search"] ||
                              [accLabel containsString:@"search"] ||
                              [accLabel containsString:@"tìm"] ||
                              [accId containsString:@"search"]);

    BOOL isTopRightIcon = NO;
    CGRect b = root.bounds;
    if (CGRectGetWidth(b) >= 16 && CGRectGetWidth(b) <= 96 &&
        CGRectGetHeight(b) >= 16 && CGRectGetHeight(b) <= 96) {
        UIWindow *win = root.window;
        if (win && CGRectGetWidth(win.bounds) > 0 && CGRectGetHeight(win.bounds) > 0) {
            CGRect frameInWin = [root convertRect:b toView:win];
            CGFloat screenW = CGRectGetWidth(win.bounds);
            if (CGRectGetMinY(frameInWin) < 140.0 && CGRectGetMaxX(frameInWin) > screenW - 105.0) {
                if ([root isKindOfClass:[UIControl class]] || [root isKindOfClass:[UIImageView class]] || root.gestureRecognizers.count > 0) {
                    isTopRightIcon = YES;
                }
            }
        }
    }

    if ((matchesSearchName && ([root isKindOfClass:[UIControl class]] || [root isKindOfClass:[UIImageView class]] || root.gestureRecognizers.count > 0)) || isTopRightIcon) {
        [self attachLongPressIfNeededToView:root];
    }

    for (UIView *sub in root.subviews) {
        [self bindLongPressToSearchViewsInView:sub depth:depth + 1];
    }
}

- (void)ensureFloatingButtonOnWindow:(UIWindow *)win {
    if (!win || CGRectGetWidth(win.bounds) < 200) return;

    if (!self.floatingBtn) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.frame = CGRectMake(CGRectGetWidth(win.bounds) - 56.0, 140.0, 42.0, 42.0);
        btn.backgroundColor = [UIColor colorWithRed:0.10 green:0.10 blue:0.14 alpha:0.88];
        btn.layer.cornerRadius = 21.0;
        btn.layer.borderWidth = 1.2;
        btn.layer.borderColor = [UIColor colorWithRed:0.12 green:0.86 blue:0.96 alpha:0.75].CGColor;
        [btn setTitle:@"🧹" forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont systemFontOfSize:20];
        [btn addTarget:self action:@selector(presentJunkMenu) forControlEvents:UIControlEventTouchUpInside];

        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
        [btn addGestureRecognizer:pan];
        self.floatingBtn = btn;
    }

    if (self.floatingBtn.superview != win) {
        [win addSubview:self.floatingBtn];
    }
    [win bringSubviewToFront:self.floatingBtn];
    [self bindLongPressToSearchViewsInView:win depth:0];
}

- (void)handlePan:(UIPanGestureRecognizer *)pan {
    UIView *v = pan.view;
    UIView *sup = v.superview;
    if (!v || !sup) return;
    CGPoint t = [pan translationInView:sup];
    v.center = CGPointMake(v.center.x + t.x, v.center.y + t.y);
    [pan setTranslation:CGPointZero inView:sup];
}

- (void)bindAllWindows {
    UIWindow *targetWin = nil;
    for (UIWindowScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]] && scene.activationState == UISceneActivationStateForegroundActive) {
            for (UIWindow *w in scene.windows) {
                if (w.isKeyWindow) { targetWin = w; break; }
            }
            if (!targetWin && scene.windows.count > 0) targetWin = scene.windows.firstObject;
        }
    }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    if (!targetWin) targetWin = [UIApplication sharedApplication].windows.firstObject;
#pragma clang diagnostic pop

    if (targetWin) {
        [self ensureFloatingButtonOnWindow:targetWin];
    }
}

- (void)onLongPress:(UILongPressGestureRecognizer *)lp {
    if (lp.state == UIGestureRecognizerStateBegan) {
        lp.enabled = NO;
        lp.enabled = YES;
        [self presentJunkMenu];
    }
}

- (void)presentJunkMenu {
    UIViewController *top = TTCFindTopVC();
    if (!top || [top isKindOfClass:[TTCJunkCleanerViewController class]]) return;

    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
    TTCJunkCleanerViewController *vc = [[TTCJunkCleanerViewController alloc] init];
    vc.modalPresentationStyle = UIModalPresentationPageSheet;
    [top presentViewController:vc animated:YES completion:nil];
}

@end

%hook UIWindow

- (void)makeKeyAndVisible {
    %orig;
    [[TTCJunkOpener shared] ensureFloatingButtonOnWindow:self];
}

- (void)layoutSubviews {
    %orig;
    if (self.isKeyWindow) {
        [[TTCJunkOpener shared] ensureFloatingButtonOnWindow:self];
    }
}

%end

%ctor {
    for (int i = 1; i <= 5; i++) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [[TTCJunkOpener shared] bindAllWindows];
        });
    }
}