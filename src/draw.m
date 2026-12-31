#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#include <stdlib.h>

static UIView *g_ov; static NSMutableDictionary *g_shapes, *g_texts;
static void onmain(dispatch_block_t b) {
    if (NSThread.isMainThread) b(); else dispatch_sync(dispatch_get_main_queue(), b);
}
void drawing_attach(void *host) {
    g_ov = [UIView new];
    g_ov.frame = UIScreen.mainScreen.bounds;
    g_ov.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    g_ov.userInteractionEnabled = NO; g_ov.backgroundColor = UIColor.clearColor;
    [(__bridge UIView *)host insertSubview:g_ov atIndex:0];
    g_shapes = [NSMutableDictionary new]; g_texts = [NSMutableDictionary new];
}
void dt_shape(int kind, int ident, int vis, double x, double y, double w, double h,
              double rr, double gg, double bb, double aa, double th, int filled) {
    onmain(^{
        if (!g_ov) return;
        NSNumber *k = @(ident);
        CALayer *L = g_shapes[k];
        if (!L) {
            L = (kind == 0) ? [CALayer new] : [CAShapeLayer new];
            L.contentsScale = UIScreen.mainScreen.scale;
            [g_ov.layer addSublayer:L]; g_shapes[k] = L;
        }
        L.hidden = !vis; if (!vis) return;
        UIColor *c = [UIColor colorWithRed:rr green:gg blue:bb alpha:aa];
        if (kind == 0) {
            L.frame = CGRectMake(x, y, w, h);
            L.backgroundColor = filled ? c.CGColor : UIColor.clearColor.CGColor;
            L.borderColor = c.CGColor; L.borderWidth = filled ? 0 : th;
            return;
        }
        CAShapeLayer *S = (CAShapeLayer *)L;
        S.fillColor = filled ? c.CGColor : UIColor.clearColor.CGColor;
        S.strokeColor = c.CGColor; S.lineWidth = th; S.path = nil;
        if (kind == 1) {
            L.frame = CGRectMake(x - w, y - w, w * 2, w * 2);
            S.path = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, w * 2, w * 2)].CGPath;
        } else {
            L.frame = g_ov.bounds;
            UIBezierPath *p = [UIBezierPath bezierPath];
            [p moveToPoint:CGPointMake(x, y)]; [p addLineToPoint:CGPointMake(w, h)];
            S.path = p.CGPath;
        }
    });
}
void dt_text(int ident, int vis, double x, double y, double rr, double gg, double bb,
             double aa, double size, int center, int outline, const char *s) {
    NSString *str = s ? [NSString stringWithUTF8String:s] : @"";
    onmain(^{
        if (!g_ov) return;
        NSNumber *k = @(ident);
        CATextLayer *T = g_texts[k];
        if (!T) { T = [CATextLayer new]; T.contentsScale = UIScreen.mainScreen.scale;
                  T.wrapped = NO; [g_ov.layer addSublayer:T]; g_texts[k] = T; }
        T.hidden = !vis; if (!vis) return;
        T.string = str; T.fontSize = size;
        T.alignmentMode = center ? kCAAlignmentCenter : kCAAlignmentLeft;
        T.foregroundColor = [UIColor colorWithRed:rr green:gg blue:bb alpha:aa].CGColor;
        if (outline) { T.shadowOpacity = 1; T.shadowRadius = 1.2; T.shadowOffset = CGSizeZero;
                       T.shadowColor = UIColor.blackColor.CGColor; } else T.shadowOpacity = 0;
        UIFont *f = [UIFont systemFontOfSize:size weight:UIFontWeightSemibold];
        CGSize sz = [str sizeWithAttributes:@{ NSFontAttributeName: f }];
        T.frame = center ? CGRectMake(x - sz.width / 2, y, sz.width + 4, sz.height + 2)
                         : CGRectMake(x, y, sz.width + 4, sz.height + 2);
    });
}
