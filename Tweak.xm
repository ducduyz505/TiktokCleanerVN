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
    _titleLabel.textAlignment = N