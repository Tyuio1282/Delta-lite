
#import <UIKit/UIKit.h>

extern int delta_exec(const void *src, size_t len, char *err, size_t errsz);
extern void drawing_attach(void *host);

static UIWindow *W;
static UIView *fab, *panel;
static UITextView *ed, *out;
static UILabel *hud;

static NSString *const KEY = @"dl_script_v2";

static NSString *loadScript(void) {
    NSString *s = [[NSUserDefaults standardUserDefaults] stringForKey:KEY];

    if (!s) {
        NSString *p = [[NSBundle mainBundle] pathForResource:@"Rivals" ofType:@"lua"];
        s = p ? [NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil] : nil;
    }

    return s ?: @"print('delta lite ready')";
}

void delta_toast(const char *msg) {
    NSString *m = msg ? @(msg) : @"";

    dispatch_async(dispatch_get_main_queue(), ^{
        if (!hud) return;

        hud.text = m;
        hud.alpha = 1;

        [UIView animateWithDuration:.35
                              delay:1.6
                            options:0
                         animations:^{
            hud.alpha = 0;
        } completion:nil];
    });
}

@interface DL : NSObject
@end

@implementation DL

+ (void)exec {
    NSData *d = [ed.text dataUsingEncoding:NSUTF8StringEncoding];

    char e[2048] = {0};
    int r = delta_exec(d.bytes, d.length, e, sizeof e);

    out.text = r ? [NSString stringWithFormat:@"ERR %s", e] : @"OK - running";

    out.textColor = r
        ? [UIColor colorWithRed:1 green:.42 blue:.42 alpha:1]
        : [UIColor colorWithRed:.42 green:1 blue:.62 alpha:1];
}

+ (void)save {
    [[NSUserDefaults standardUserDefaults] setObject:ed.text forKey:KEY];
    out.text = @"saved";
    out.textColor = [UIColor colorWithWhite:.8 alpha:1];
}

+ (void)reset {
    ed.text = loadScript();
}

+ (void)open {
    panel.hidden = NO;
}

+ (void)close {
    panel.hidden = YES;
    [ed resignFirstResponder];
}

+ (void)drag:(UIPanGestureRecognizer *)g {
    CGPoint t = [g translationInView:W];

    fab.center = CGPointMake(
        fab.center.x + t.x,
        fab.center.y + t.y
    );

    [g setTranslation:CGPointZero inView:W];
}

@end

static UIButton *mkBtn(NSString *t, CGRect r, UIColor *c, SEL a) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];

    b.frame = r;
    [b setTitle:t forState:UIControlStateNormal];

    b.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightHeavy];
    [b setTitleColor:c forState:UIControlStateNormal];

    b.backgroundColor = [UIColor colorWithWhite:1 alpha:.09];
    b.layer.cornerRadius = 9;

    if (a) {
        [b addTarget:[DL class]
              action:a
    forControlEvents:UIControlEventTouchUpInside];
    }

    return b;
}

void delta_ui_init(void) {
    UIWindowScene *scene = nil;

    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if ([s isKindOfClass:UIWindowScene.class]) {
            scene = (UIWindowScene *)s;
            break;
        }
    }

    W = scene
        ? [[UIWindow alloc] initWithWindowScene:scene]
        : [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];

    W.windowLevel = UIWindowLevelAlert + 2;
    W.backgroundColor = UIColor.clearColor;

    UIViewController *vc = [UIViewController new];
    vc.view.backgroundColor = UIColor.clearColor;

    W.rootViewController = vc;
    [W makeKeyAndVisible];

    CGRect b = UIScreen.mainScreen.bounds;

    fab = mkBtn(
        @"Δ",
        CGRectMake(b.size.width - 64, b.size.height * 0.60, 50, 50),
        [UIColor colorWithRed:.42 green:1 blue:.62 alpha:1],
        @selector(open)
    );

    fab.titleLabel.font = [UIFont systemFontOfSize:24 weight:UIFontWeightHeavy];
    fab.backgroundColor = [UIColor colorWithRed:.07 green:.07 blue:.09 alpha:.85];
    fab.layer.cornerRadius = 25;

    [fab addGestureRecognizer:
        [[UIPanGestureRecognizer alloc]
            initWithTarget:[DL class]
                    action:@selector(drag:)]];

    [vc.view addSubview:fab];

    const CGFloat PW = 372;
    const CGFloat PH = 470;

    panel = [[UIView alloc]
        initWithFrame:CGRectMake(
            (b.size.width - PW) / 2,
            (b.size.height - PH) / 2,
            PW,
            PH
        )];

    panel.backgroundColor = [UIColor colorWithRed:.06 green:.06 blue:.08 alpha:.94];
    panel.layer.cornerRadius = 16;
    panel.clipsToBounds = YES;
    panel.hidden = YES;

    [vc.view addSubview:panel];

    UILabel *title = [[UILabel alloc]
        initWithFrame:CGRectMake(14, 6, 240, 34)];

    title.text = @"Δ DELTALITE";
    title.textColor = UIColor.whiteColor;
    title.font = [UIFont systemFontOfSize:14 weight:UIFontWeightHeavy];

    [panel addSubview:title];

    [panel addSubview:mkBtn(
        @"×",
        CGRectMake(PW - 40, 8, 30, 30),
        [UIColor colorWithWhite:.8 alpha:1],
        @selector(close)
    )];

    ed = [[UITextView alloc]
        initWithFrame:CGRectMake(12, 44, PW - 24, 250)];

    ed.backgroundColor = [UIColor colorWithWhite:1 alpha:.06];
    ed.textColor = [UIColor colorWithWhite:.92 alpha:1];

    ed.font = [UIFont monospacedSystemFontOfSize:11.5
                                          weight:UIFontWeightRegular];

    ed.autocorrectionType = UITextAutocorrectionTypeNo;
    ed.spellCheckingType = UITextSpellCheckingTypeNo;
    ed.smartQuotesType = UITextSmartQuotesTypeNo;
    ed.smartDashesType = UITextSmartDashesTypeNo;

    ed.layer.cornerRadius = 10;
    ed.text = loadScript();
    ed.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;

    [panel addSubview:ed];

    [panel addSubview:mkBtn(
        @"EXECUTE",
        CGRectMake(12, 300, 150, 36),
        [UIColor colorWithRed:.42 green:1 blue:.62 alpha:1],
        @selector(exec)
    )];

    [panel addSubview:mkBtn(
        @"SAVE",
        CGRectMake(170, 300, 70, 36),
        UIColor.whiteColor,
        @selector(save)
    )];

    [panel addSubview:mkBtn(
        @"RELOAD",
        CGRectMake(246, 300, 82, 36),
        UIColor.whiteColor,
        @selector(reset)
    )];

    out = [[UITextView alloc]
        initWithFrame:CGRectMake(12, 342, PW - 24, 116)];

    out.backgroundColor = [UIColor colorWithWhite:1 alpha:.05];
    out.textColor = [UIColor colorWithWhite:.8 alpha:1];

    out.font = [UIFont monospacedSystemFontOfSize:11.5
                                           weight:UIFontWeightRegular];

    out.editable = NO;
    out.layer.cornerRadius = 10;
    out.text = @"ready - press EXECUTE";

    [panel addSubview:out];

    hud = [[UILabel alloc]
        initWithFrame:CGRectMake(0, 60, b.size.width, 34)];

    hud.textAlignment = NSTextAlignmentCenter;
    hud.textColor = UIColor.whiteColor;

    hud.font = [UIFont systemFontOfSize:15 weight:UIFontWeightBold];

    hud.layer.shadowOpacity = .8;
    hud.layer.shadowRadius = 4;
    hud.layer.shadowOffset = CGSizeZero;

    hud.alpha = 0;

    [vc.view addSubview:hud];

    drawing_attach((void *)vc.view);
}
