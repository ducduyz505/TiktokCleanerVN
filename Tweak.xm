#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSString * const kTTCFontStyleKey = @"TTC_FontStyleMode";
// 0: Mặc định, 1: Avenir Next, 2: Menlo, 3: System Rounded, 4: Georgia, 5: Courier New, 6: Helvetica Neue

static NSInteger const kTTCBelowASJTag = 889955;
static NSInteger const kTTCBoxTag = 991001;
static NSInteger const kTTCBtnTag = 991002;

static NSInteger ttcFontMode(void) {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    return [ud objectForKey:kTTCFontStyleKey] ? [ud integerForKey:kTTCFontStyleKey] : 0;
}

static void ttcSetFontMode(NSInteger mode) {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    [ud setInteger:mode forKey:kTTCFontStyleKey];
    [ud synchronize];
}

static NSString *ttcFontModeName(NSInteger mode) {
    switch (mode) {
        case 1: return @"Avenir Next";
        case 2: return @"Menlo";
        case 3: return @"System Rounded";
        case 4: return @"Georgia";
        case 5: return @"Courier New";
        case 6: return @"Helvetica Neue";
        default: return @"Mặc định";
    }
}

static BOOL ttcIsAtLeastIOS(NSInteger major, NSInteger minor) {
    NSOperatingSystemVersion ver = { major, minor, 0 };
    return [[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:ver];
}

static UIFont *ttcMapFont(UIFont *origFont) {
    NSInteger mode = ttcFontMode();
    if (mode == 0 || !origFont) return origFont;

    CGFloat size = origFont.pointSize > 0 ? origFont.pointSize : 14.0f;
    UIFont *mapped = nil;

    switch (mode) {
        case 1:
            mapped = [UIFont fontWithName:@"AvenirNext-Medium" size:size] ?: [UIFont fontWithName:@"AvenirNext-Regular" size:size];
            break;
        case 2:
            mapped = [UIFont fontWithName:@"Menlo-Regular" size:size] ?: [UIFont monospacedSystemFontOfSize:size weight:UIFontWeightRegular];
            break;
        case 3:
            if (ttcIsAtLeastIOS(13, 0)) {
                UIFont *base = [UIFont systemFontOfSize:size weight:UIFontWeightRegular];
                UIFontDescriptor *desc = [base.fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignRounded];
                if (desc) {
                    mapped = [UIFont fontWithDescriptor:desc size:size];
                }
            }
            break;
        case 4:
            mapped = [UIFont fontWithName:@"Georgia" size:size];
            break;
        case 5:
            mapped = [UIFont fontWithName:@"CourierNewPSMT" size:size] ?: [UIFont fontWithName:@"Courier New" size:size];
            break;
        case 6:
            mapped = [UIFont fontWithName:@"HelveticaNeue" size:size] ?: [UIFont fontWithName:@"Helvetica Neue" size:size];
            break;
        default:
            break;
    }

    return mapped ?: origFont;
}

// ============================================================================
// 1. QUÉT & DỌN DẸP TỆP RÁC THEO TỪNG NHÁNH
// ============================================================================
static NSString *ttcGurdCachePath(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *appSupportDir = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES) firstObject];
    if (appSupportDir.length > 0) {
        NSString *p = [appSupportDir stringByAppendingPathComponent:@"gurd_cache"];
        if ([fm fileExistsAtPath:p]) return p;
    }
    NSString *home = NSHomeDirectory();
    NSString *p1 = [home stringByAppendingPathComponent:@"Library/Application Support/gurd_cache"];
    if ([fm fileExistsAtPath:p1]) return p1;
    return [home stringByAppendingPathComponent:@"Application Support/gurd_cache"];
}

static unsigned long long ttcDirectorySizeAtPath(NSString *path, NSFileManager *fm) {
    if (!path || path.length == 0) return 0;
    BOOL isDir = NO;
    if (![fm fileExistsAtPath:path isDirectory:&isDir]) return 0;

    NSDictionary<NSFileAttributeKey, id> *attrs = [fm attributesOfItemAtPath:path error:nil];
    if (!isDir) {
        return [attrs[NSFileSize] unsignedLongLongValue];
    }

    unsigned long long total = 0;
    NSArray<NSString *> *subpaths = [fm subpathsAtPath:path];
    for (NSString *rel in subpaths) {
        NSString *full = [path stringByAppendingPathComponent:rel];
        NSDictionary<NSFileAttributeKey, id> *fAttrs = [fm attributesOfItemAtPath:full error:nil];
        if ([fAttrs[NSFileType] isEqualToString:NSFileTypeRegular]) {
            total += [fAttrs[NSFileSize] unsignedLongLongValue];
        }
    }
    return total;
}

static unsigned long long ttcCleanPathContents(NSString *path, NSFileManager *fm) {
    if (!path || path.length == 0) return 0;
    BOOL isDir = NO;
    if (![fm fileExistsAtPath:path isDirectory:&isDir]) return 0;

    unsigned long long before = ttcDirectorySizeAtPath(path, fm);
    if (!isDir) {
        return [fm removeItemAtPath:path error:nil] ? before : 0;
    }

    NSArray<NSString *> *items = [fm contentsOfDirectoryAtPath:path error:nil];
    for (NSString *item in items) {
        NSString *fullPath = [path stringByAppendingPathComponent:item];
        [fm removeItemAtPath:fullPath error:nil];
    }

    unsigned long long after = ttcDirectorySizeAtPath(path, fm);
    return (before > after) ? (before - after) : 0;
}

static double ttcBytesToMB(unsigned long long bytes) {
    return (double)bytes / (1024.0 * 1024.0);
}

static void ttcScanJunkMB(double *outCacheMB, double *outTmpMB, double *outGurdMB, double *outTotalMB) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *cacheDir = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) firstObject] ?: @"";
    NSString *tmpDir = NSTemporaryDirectory() ?: @"";
    NSString *gurdDir = ttcGurdCachePath();

    double cMB = ttcBytesToMB(ttcDirectorySizeAtPath(cacheDir, fm));
    double tMB = ttcBytesToMB(ttcDirectorySizeAtPath(tmpDir, fm));
    double gMB = ttcBytesToMB(ttcDirectorySizeAtPath(gurdDir, fm));

    if (outCacheMB) *outCacheMB = cMB;
    if (outTmpMB) *outTmpMB = tMB;
    if (outGurdMB) *outGurdMB = gMB;
    if (outTotalMB) *outTotalMB = cMB + tMB + gMB;
}

// ============================================================================
// 2. VÒNG ĐO DUNG LƯỢNG GRADIENT (CYAN -> PINK)
// ============================================================================
@interface TTCRingGaugeView : UIView
@property (nonatomic, strong) UILabel *sizeLabel;
@property (nonatomic, strong) UILabel *subLabel;
@property (nonatomic, strong) UIView *statusPill;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) CAShapeLayer *trackLayer;
@property (nonatomic, strong) CAShapeLayer *progressLayer;
@property (nonatomic, strong) CAGradientLayer *gradientLayer;
- (void)setValueMB:(double)mb cleaned:(BOOL)cleaned;
@end

@implementation TTCRingGaugeView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];

        _trackLayer = [CAShapeLayer layer];
        _trackLayer.fillColor = [UIColor clearColor].CGColor;
        _trackLayer.strokeColor = [UIColor colorWithWhite:1.0f alpha:0.10f].CGColor;
        _trackLayer.lineWidth = 11.0f;
        [self.layer addSublayer:_trackLayer];

        _progressLayer = [CAShapeLayer layer];
        _progressLayer.fillColor = [UIColor clearColor].CGColor;
        _progressLayer.strokeColor = [UIColor whiteColor].CGColor;
        _progressLayer.lineWidth = 11.0f;
        _progressLayer.lineCap = kCALineCapRound;
        _progressLayer.strokeStart = 0.0f;
        _progressLayer.strokeEnd = 0.0f;

        _gradientLayer = [CAGradientLayer layer];
        _gradientLayer.startPoint = CGPointMake(0.0f, 0.2f);
        _gradientLayer.endPoint = CGPointMake(1.0f, 0.8f);
        _gradientLayer.colors = @[
            (id)[UIColor colorWithRed:0.12f green:0.86f blue:0.96f alpha:1.0f].CGColor,
            (id)[UIColor colorWithRed:0.45f green:0.55f blue:0.98f alpha:1.0f].CGColor,
            (id)[UIColor colorWithRed:0.98f green:0.22f blue:0.48f alpha:1.0f].CGColor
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
        _subLabel.textColor = [UIColor colorWithWhite:0.78f alpha:1.0f];
        _subLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
        _subLabel.textAlignment = NSTextAlignmentCenter;
        [self addSubview:_subLabel];

        _statusPill = [[UIView alloc] init];
        _statusPill.backgroundColor = [UIColor colorWithRed:0.25f green:0.10f blue:0.14f alpha:0.85f];
        _statusPill.layer.cornerRadius = 11.0f;
        _statusPill.layer.borderWidth = 1.0f;
        _statusPill.layer.borderColor = [UIColor colorWithRed:0.98f green:0.25f blue:0.45f alpha:0.35f].CGColor;
        [self addSubview:_statusPill];

        _statusLabel = [[UILabel alloc] init];
        _statusLabel.text = @"Tình trạng: Cần dọn dẹp";
        _statusLabel.textColor = [UIColor colorWithRed:1.0f green:0.36f blue:0.52f alpha:1.0f];
        _statusLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
        _statusLabel.textAlignment = NSTextAlignmentCenter;
        [_statusPill addSubview:_statusLabel];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGPoint center = CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds));
    CGFloat radius = MIN(CGRectGetWidth(self.bounds), CGRectGetHeight(self.bounds)) * 0.5f - 14.0f;
    if (radius < 20.0f) radius = 20.0f;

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
    _statusPill.frame = CGRectMake((CGRectGetWidth(self.bounds) - 156) * 0.5f, center.y + 20, 156, 22);
    _statusLabel.frame = _statusPill.bounds;
}

- (void)setValueMB:(double)mb cleaned:(BOOL)cleaned {
    _sizeLabel.text = [NSString stringWithFormat:@"%.1f MB", mb];

    BOOL isClean = cleaned || mb < 0.1;
    if (isClean) {
        _progressLayer.strokeEnd = 0.0f;
        _gradientLayer.hidden = YES;
        _statusLabel.text = @"Tình trạng: Đã sạch sẽ";
        _statusLabel.textColor = [UIColor colorWithRed:0.18f green:0.90f blue:0.72f alpha:1.0f];
        _statusPill.backgroundColor = [UIColor colorWithRed:0.08f green:0.24f blue:0.20f alpha:0.85f];
        _statusPill.layer.borderColor = [UIColor colorWithRed:0.18f green:0.90f blue:0.72f alpha:0.35f].CGColor;
    } else {
        _gradientLayer.hidden = NO;
        CGFloat ratio = MIN(1.0f, MAX(0.12f, mb / 500.0f));
        _progressLayer.strokeEnd = ratio;
        _statusLabel.text = @"Tình trạng: Cần dọn dẹp";
        _statusLabel.textColor = [UIColor colorWithRed:1.0f green:0.36f blue:0.52f alpha:1.0f];
        _statusPill.backgroundColor = [UIColor colorWithRed:0.25f green:0.10f blue:0.14f alpha:0.85f];
        _statusPill.layer.borderColor = [UIColor colorWithRed:0.98f green:0.25f blue:0.45f alpha:0.35f].CGColor;
    }
}

@end

// ============================================================================
// 3. MÀN HÌNH CHÍNH TIKTOKCLEANER (DARK UI + CUSTOM FONT)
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
@property (nonatomic, strong) UIButton *fontPickerBtn;
@property (nonatomic, strong) UILabel *footerLabel;

- (UILabel *)makeRowInCard:(UIView *)card yOffset:(CGFloat)y icon:(NSString *)icon title:(NSString *)title subtitle:(NSString *)sub;
- (void)refreshSizesWithCleanedFlag:(BOOL)cleaned;
- (void)updateFontBtnTitle;
- (void)openFontPicker;
- (void)runCleanNow;
- (void)closeVC;
@end

@implementation TTCJunkCleanerViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.07f green:0.07f blue:0.09f alpha:1.0f];

    _scrollView = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    _scrollView.alwaysBounceVertical = YES;
    [self.view addSubview:_scrollView];

    _grabberView = [[UIView alloc] init];
    _grabberView.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.22f];
    _grabberView.layer.cornerRadius = 2.5f;
    [_scrollView addSubview:_grabberView];

    _titleLabel = [[UILabel alloc] init];
    _titleLabel.text = @"🧹TikTokCleaner";
    _titleLabel.textColor = [UIColor whiteColor];
    _titleLabel.font = [UIFont systemFontOfSize:21 weight:UIFontWeightBold];
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    [_scrollView addSubview:_titleLabel];

    _subtitleLabel = [[UILabel alloc] init];
    _subtitleLabel.text = @"Bộ công cụ dọn dẹp tệp rác & tùy chỉnh font";
    _subtitleLabel.textColor = [UIColor colorWithWhite:0.65f alpha:1.0f];
    _subtitleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    _subtitleLabel.textAlignment = NSTextAlignmentCenter;
    [_scrollView addSubview:_subtitleLabel];

    _doneButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_doneButton setTitle:@"Xong" forState:UIControlStateNormal];
    [_doneButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _doneButton.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    _doneButton.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.12f];
    _doneButton.layer.cornerRadius = 17.0f;
    [_doneButton addTarget:self action:@selector(closeVC) forControlEvents:UIControlEventTouchUpInside];
    [_scrollView addSubview:_doneButton];

    _ringView = [[TTCRingGaugeView alloc] init];
    [_scrollView addSubview:_ringView];

    _cardView = [[UIView alloc] init];
    _cardView.backgroundColor = [UIColor colorWithRed:0.12f green:0.12f blue:0.15f alpha:0.96f];
    _cardView.layer.cornerRadius = 18.0f;
    _cardView.layer.borderWidth = 1.0f;
    _cardView.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.08f].CGColor;
    [_scrollView addSubview:_cardView];

    _cardHeaderLabel = [[UILabel alloc] init];
    _cardHeaderLabel.text = @"CHI TIẾT BỘ NHỚ TẠM";
    _cardHeaderLabel.textColor = [UIColor colorWithWhite:0.55f alpha:1.0f];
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
    _dividerView.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.08f];
    [_cardView addSubview:_dividerView];

    _totalSummaryLabel = [[UILabel alloc] init];
    _totalSummaryLabel.text = @"Tổng cộng có thể giải phóng: ~0.0 MB";
    _totalSummaryLabel.textColor = [UIColor colorWithWhite:0.62f alpha:1.0f];
    _totalSummaryLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    _totalSummaryLabel.textAlignment = NSTextAlignmentCenter;
    [_cardView addSubview:_totalSummaryLabel];

    _cleanButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [_cleanButton setTitle:@"🧹🔥 DỌN DẸP NGAY" forState:UIControlStateNormal];
    [_cleanButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _cleanButton.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightBold];
    _cleanButton.layer.cornerRadius = 24.0f;
    _cleanButton.clipsToBounds = YES;

    _cleanBtnGradient = [CAGradientLayer layer];
    _cleanBtnGradient.startPoint = CGPointMake(0.0f, 0.5f);
    _cleanBtnGradient.endPoint = CGPointMake(1.0f, 0.5f);
    _cleanBtnGradient.colors = @[
        (id)[UIColor colorWithRed:0.96f green:0.24f blue:0.48f alpha:1.0f].CGColor,
        (id)[UIColor colorWithRed:0.12f green:0.84f blue:0.95f alpha:1.0f].CGColor
    ];
    [_cleanButton.layer insertSublayer:_cleanBtnGradient atIndex:0];
    [_cleanButton addTarget:self action:@selector(runCleanNow) forControlEvents:UIControlEventTouchUpInside];
    [_scrollView addSubview:_cleanButton];

    _fontPickerBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    _fontPickerBtn.backgroundColor = [UIColor colorWithRed:0.14f green:0.15f blue:0.20f alpha:0.98f];
    _fontPickerBtn.layer.cornerRadius = 14.0f;
    _fontPickerBtn.layer.borderWidth = 1.0f;
    _fontPickerBtn.layer.borderColor = [UIColor colorWithRed:0.12f green:0.86f blue:0.96f alpha:0.35f].CGColor;
    [_fontPickerBtn setTitleColor:[UIColor colorWithRed:0.25f green:0.90f blue:1.0f alpha:1.0f] forState:UIControlStateNormal];
    _fontPickerBtn.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    [_fontPickerBtn addTarget:self action:@selector(openFontPicker) forControlEvents:UIControlEventTouchUpInside];
    [_scrollView addSubview:_fontPickerBtn];
    [self updateFontBtnTitle];

    _footerLabel = [[UILabel alloc] init];
    _footerLabel.text = @"Dev by Đức Duy👑 • TikTokCleaner • Phiên bản 2.50.505";
    _footerLabel.textColor = [UIColor colorWithWhite:0.44f alpha:1.0f];
    _footerLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
    _footerLabel.textAlignment = NSTextAlignmentCenter;
    [_scrollView addSubview:_footerLabel];

    [self refreshSizesWithCleanedFlag:NO];
}

- (void)updateFontBtnTitle {
    [_fontPickerBtn setTitle:[NSString stringWithFormat:@"🔤 Custom Font: %@", ttcFontModeName(ttcFontMode())]
                  forState:UIControlStateNormal];
}

- (void)openFontPicker {
    NSInteger cur = ttcFontMode();
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Chọn kiểu font chữ"
                                                                  message:[NSString stringWithFormat:@"Đang dùng: %@", ttcFontModeName(cur)]
                                                           preferredStyle:UIAlertControllerStyleActionSheet];

    NSArray<NSNumber *> *modes = @[@0, @1, @2, @3, @4, @5, @6];
    for (NSNumber *num in modes) {
        NSInteger m = [num integerValue];
        NSString *label = (m == cur)
            ? [NSString stringWithFormat:@"✓ %@", ttcFontModeName(m)]
            : ttcFontModeName(m);
        __weak typeof(self) weakSelf = self;
        [sheet addAction:[UIAlertAction actionWithTitle:label
                                                 style:UIAlertActionStyleDefault
                                               handler:^(__unused UIAlertAction *a) {
            ttcSetFontMode(m);
            [weakSelf updateFontBtnTitle];
            if (ttcIsAtLeastIOS(13, 0)) {
                for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
                    if ([scene isKindOfClass:[UIWindowScene class]]) {
                        for (UIWindow *w in ((UIWindowScene *)scene).windows) {
                            [w setNeedsLayout];
                            [w layoutIfNeeded];
                        }
                    }
                }
            }
        }]];
    }

    [sheet addAction:[UIAlertAction actionWithTitle:@"Đóng"
                                             style:UIAlertActionStyleCancel
                                           handler:nil]];

    if ([UIDevice currentDevice].userInterfaceIdiom == UIUserInterfaceIdiomPad) {
        sheet.popoverPresentationController.sourceView = _fontPickerBtn;
        sheet.popoverPresentationController.sourceRect = _fontPickerBtn.bounds;
    }

    [self presentViewController:sheet animated:YES completion:nil];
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
    sLbl.textColor = [UIColor colorWithWhite:0.55f alpha:1.0f];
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
    CGFloat margin = 16.0f;
    CGFloat contentW = w - margin * 2.0f;

    _grabberView.frame = CGRectMake((w - 36.0f) * 0.5f, 8.0f, 36.0f, 5.0f);
    _titleLabel.frame = CGRectMake(70.0f, 20.0f, w - 140.0f, 26.0f);
    _subtitleLabel.frame = CGRectMake(20.0f, 46.0f, w - 40.0f, 18.0f);
    _doneButton.frame = CGRectMake(w - margin - 68.0f, 22.0f, 68.0f, 34.0f);

    CGFloat ringSize = 210.0f;
    _ringView.frame = CGRectMake((w - ringSize) * 0.5f, 74.0f, ringSize, ringSize);

    CGFloat cardTop = CGRectGetMaxY(_ringView.frame) + 12.0f;
    CGFloat cardH = 236.0f;
    _cardView.frame = CGRectMake(margin, cardTop, contentW, cardH);
    _cardHeaderLabel.frame = CGRectMake(14.0f, 12.0f, contentW - 28.0f, 16.0f);
    _dividerView.frame = CGRectMake(14.0f, cardH - 36.0f, contentW - 28.0f, 1.0f);
    _totalSummaryLabel.frame = CGRectMake(14.0f, cardH - 30.0f, contentW - 28.0f, 22.0f);

    for (UIView *sub in _cardView.subviews) {
        if ([sub isKindOfClass:[UILabel class]] && sub != _cardHeaderLabel && sub != _totalSummaryLabel) {
            UILabel *l = (UILabel *)sub;
            if (l.textAlignment == NSTextAlignmentRight) {
                l.frame = CGRectMake(contentW - 114.0f, CGRectGetMinY(l.frame), 100.0f, 22.0f);
            }
        }
    }

    CGFloat btnTop = CGRectGetMaxY(_cardView.frame) + 16.0f;
    _cleanButton.frame = CGRectMake(margin, btnTop, contentW, 48.0f);
    _cleanBtnGradient.frame = _cleanButton.bounds;

    CGFloat fontTop = CGRectGetMaxY(_cleanButton.frame) + 12.0f;
    _fontPickerBtn.frame = CGRectMake(margin, fontTop, contentW, 44.0f);

    _footerLabel.frame = CGRectMake(margin, CGRectGetMaxY(_fontPickerBtn.frame) + 16.0f, contentW, 16.0f);

    _scrollView.contentSize = CGSizeMake(w, CGRectGetMaxY(_footerLabel.frame) + 24.0f);
}

- (void)refreshSizesWithCleanedFlag:(BOOL)cleaned {
    double cacheMB = 0, tmpMB = 0, gurdMB = 0, totalMB = 0;
    ttcScanJunkMB(&cacheMB, &tmpMB, &gurdMB, &totalMB);

    _cacheSizeLabel.text = [NSString stringWithFormat:@"%.1f MB", cacheMB];
    _tmpSizeLabel.text = [NSString stringWithFormat:@"%.1f MB", tmpMB];
    _gurdSizeLabel.text = [NSString stringWithFormat:@"%.1f MB", gurdMB];
    _totalSummaryLabel.text = [NSString stringWithFormat:@"Tổng cộng có thể giải phóng: ~%.1f MB", totalMB];
    [_ringView setValueMB:totalMB cleaned:cleaned];
}

- (void)runCleanNow {
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];

    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *cacheDir = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) firstObject] ?: @"";
    NSString *tmpDir = NSTemporaryDirectory() ?: @"";
    NSString *gurdDir = ttcGurdCachePath();

    unsigned long long freedBytes = 0;
    freedBytes += ttcCleanPathContents(cacheDir, fm);
    freedBytes += ttcCleanPathContents(tmpDir, fm);
    freedBytes += ttcCleanPathContents(gurdDir, fm);

    [self refreshSizesWithCleanedFlag:YES];

    NSString *msg = [NSString stringWithFormat:@"Đã giải phóng ~%.2f MB (Caches, tmp và gurd_cache).", ttcBytesToMB(freedBytes)];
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
// 4. HELPER MỞ BẢNG & GẮN KHỐI DƯỚI ASJ / TRANG CÀI ĐẶT (CẢ IPA TRẮNG)
// ============================================================================
static UIWindow *ttcKeyWindow(void) {
    if (ttcIsAtLeastIOS(13, 0)) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (scene.activationState == UISceneActivationStateForegroundActive &&
                [scene isKindOfClass:[UIWindowScene class]]) {
                UIWindowScene *ws = (UIWindowScene *)scene;
                for (UIWindow *win in ws.windows) {
                    if (win.isKeyWindow) return win;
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

static UIViewController *ttcTopVC(void) {
    UIViewController *top = ttcKeyWindow().rootViewController;
    while (top.presentedViewController) {
        top = top.presentedViewController;
    }
    return top;
}

static void ttcPresentCleanerVC(void) {
    UIViewController *host = ttcTopVC();
    if (!host || [host isKindOfClass:[TTCJunkCleanerViewController class]]) return;

    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
    TTCJunkCleanerViewController *vc = [[TTCJunkCleanerViewController alloc] init];
    vc.modalPresentationStyle = UIModalPresentationPageSheet;
    [host presentViewController:vc animated:YES completion:nil];
}

@interface TTCQuickMenuHelper : NSObject
+ (void)ttcOpenCleaner;
@end

@implementation TTCQuickMenuHelper
+ (void)ttcOpenCleaner {
    ttcPresentCleanerVC();
}
@end

static NSString *ttcCurrentJunkBadgeText(void) {
    double totalMB = 0;
    ttcScanJunkMB(NULL, NULL, NULL, &totalMB);
    if (totalMB < 0.1) {
        return @"🧹 TikTokCleaner • Rác: 0.0 MB (Sạch)";
    }
    return [NSString stringWithFormat:@"🧹 TikTokCleaner • Có %.1f MB rác", totalMB];
}

static BOOL ttcViewContainsAnyKeyword(UIView *view, NSArray<NSString *> *keywords, int depth) {
    if (!view || depth > 12) return NO;

    if ([view isKindOfClass:[UILabel class]]) {
        NSString *txt = ((UILabel *)view).text ?: @"";
        for (NSString *kw in keywords) {
            if ([txt containsString:kw]) {
                return YES;
            }
        }
    }

    for (UIView *sub in view.subviews) {
        if (ttcViewContainsAnyKeyword(sub, keywords, depth + 1)) {
            return YES;
        }
    }
    return NO;
}

static BOOL ttcShouldAttachBelowASJOrSettings(UITableView *tv) {
    if (!tv || tv.bounds.size.width < 120) return NO;

    if (ttcViewContainsAnyKeyword(tv, @[@"ASJTok", @"ASJ tools", @"ASJ"], 0)) {
        return YES;
    }

    UIResponder *r = tv;
    while (r) {
        if ([r isKindOfClass:[UIViewController class]]) {
            NSString *cls = NSStringFromClass([r class]);
            if ([cls containsString:@"Setting"] ||
                [cls containsString:@"Profile"] ||
                [cls containsString:@"Account"]) {
                return YES;
            }
        }
        r = [r nextResponder];
    }

    return ttcViewContainsAnyKeyword(tv, @[
        @"Cài đặt và quyền riêng tư",
        @"Settings and privacy",
        @"Số dư",
        @"Trung tâm hoạt động"
    ], 0);
}

%hook UITableView
- (void)layoutSubviews {
    %orig;
    if (!ttcShouldAttachBelowASJOrSettings(self)) return;

    UIView *wrap = [self viewWithTag:kTTCBelowASJTag];
    if (!wrap) {
        wrap = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.bounds.size.width, 78)];
        wrap.tag = kTTCBelowASJTag;
        wrap.backgroundColor = [UIColor clearColor];

        UIView *box = [[UIView alloc] initWithFrame:CGRectMake(16, 10, self.bounds.size.width - 32, 58)];
        box.tag = kTTCBoxTag;
        box.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        box.backgroundColor = [UIColor colorWithRed:0.11f green:0.12f blue:0.16f alpha:0.98f];
        box.layer.cornerRadius = 14.0f;
        box.layer.borderWidth = 1.2f;
        box.layer.borderColor = [UIColor colorWithRed:0.12f green:0.86f blue:0.96f alpha:0.65f].CGColor;

        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
        btn.tag = kTTCBtnTag;
        btn.frame = box.bounds;
        btn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        btn.tintColor = [UIColor colorWithRed:0.18f green:0.90f blue:1.0f alpha:1.0f];
        btn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightBold];

        SEL act = NSSelectorFromString(@"ttcOpenCleaner");
        Class helperCls = objc_getClass("TTCQuickMenuHelper");
        if (helperCls && [helperCls respondsToSelector:act]) {
            [btn addTarget:helperCls action:act forControlEvents:UIControlEventTouchUpInside];
        }

        [box addSubview:btn];
        [wrap addSubview:box];
        self.tableFooterView = wrap;
    }

    UIView *box = [wrap viewWithTag:kTTCBoxTag];
    UIButton *btn = (UIButton *)[box viewWithTag:kTTCBtnTag];
    if (btn) {
        [btn setTitle:ttcCurrentJunkBadgeText() forState:UIControlStateNormal];
    }
}
%end

%hook UILabel
- (void)setFont:(UIFont *)font {
    %orig(ttcMapFont(font));
}
%end

%hook UITextView
- (void)setFont:(UIFont *)font {
    %orig(ttcMapFont(font));
}
%end