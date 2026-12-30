// clang -fobjc-arc -O2 -framework AppKit -framework CoreGraphics app/Icon.m -o .build/Icon
#import <AppKit/AppKit.h>

// All artwork uses a 1024-point canvas, with the origin at the lower left.
static NSColor *ink(unsigned rgb, CGFloat opacity) {
    return [NSColor colorWithSRGBRed:(rgb >> 16) / 255.0
                              green:((rgb >> 8) & 255) / 255.0
                               blue:(rgb & 255) / 255.0 alpha:opacity];
}

static void iconShadow(unsigned rgb, CGFloat opacity, CGFloat offset, CGFloat radius) {
    // NSShadow uses device coordinates regardless of the drawing transform.
    CGFloat scale = CGContextGetCTM(NSGraphicsContext.currentContext.CGContext).a;
    NSShadow *s = [NSShadow new];
    s.shadowColor = ink(rgb, opacity);
    s.shadowOffset = NSMakeSize(0, offset * scale);
    s.shadowBlurRadius = radius * scale;
    [s set];
}

static void tile(void) {
    NSBezierPath *shape = [NSBezierPath bezierPath];
    [shape moveToPoint:NSMakePoint(370, 924)];
    [shape lineToPoint:NSMakePoint(654, 924)];
    [shape curveToPoint:NSMakePoint(924, 654) controlPoint1:NSMakePoint(872, 924) controlPoint2:NSMakePoint(924, 872)];
    [shape lineToPoint:NSMakePoint(924, 370)];
    [shape curveToPoint:NSMakePoint(654, 100) controlPoint1:NSMakePoint(924, 152) controlPoint2:NSMakePoint(872, 100)];
    [shape lineToPoint:NSMakePoint(370, 100)];
    [shape curveToPoint:NSMakePoint(100, 370) controlPoint1:NSMakePoint(152, 100) controlPoint2:NSMakePoint(100, 152)];
    [shape lineToPoint:NSMakePoint(100, 654)];
    [shape curveToPoint:NSMakePoint(370, 924) controlPoint1:NSMakePoint(100, 872) controlPoint2:NSMakePoint(152, 924)];
    [shape closePath];
    [NSGraphicsContext saveGraphicsState];
    iconShadow(0x001325, .34, -14, 24);
    [ink(0x0a233b, 1) setFill];
    [shape fill];
    [NSGraphicsContext restoreGraphicsState];

    [NSGraphicsContext saveGraphicsState];
    [shape addClip];
    NSGradient *base = [[NSGradient alloc] initWithColors:@[
        ink(0x1c527d, 1), ink(0x0b284a, 1), ink(0x06152d, 1)]];
    [base drawInBezierPath:shape angle:-68];
    NSGradient *glow = [[NSGradient alloc] initWithStartingColor:ink(0x10eec1, .47)
                                                    endingColor:ink(0x10eec1, 0)];
    [glow drawFromCenter:NSMakePoint(812, 863) radius:0 toCenter:NSMakePoint(812, 863) radius:625 options:0];
    [ink(0xd2ffff, .18) setStroke];
    shape.lineWidth = 8;
    [shape stroke];
    [NSGraphicsContext restoreGraphicsState];
}

static void microphone(BOOL small) {
    NSBezierPath *stand = [NSBezierPath bezierPath];
    [stand moveToPoint:NSMakePoint(273, 539)];
    [stand lineToPoint:NSMakePoint(273, 523)];
    [stand appendBezierPathWithArcWithCenter:NSMakePoint(465, 523) radius:192 startAngle:180 endAngle:360];
    [stand lineToPoint:NSMakePoint(657, 539)];
    [stand moveToPoint:NSMakePoint(465, 331)];
    [stand lineToPoint:NSMakePoint(465, 245)];
    [stand moveToPoint:NSMakePoint(366, 245)];
    [stand lineToPoint:NSMakePoint(564, 245)];
    stand.lineCapStyle = NSLineCapStyleRound;
    stand.lineWidth = small ? 62 : 52;
    NSBezierPath *body = [NSBezierPath bezierPathWithRoundedRect:NSMakeRect(343, 405, 244, 396)
                                                        xRadius:122 yRadius:122];
    [NSGraphicsContext saveGraphicsState];
    iconShadow(0x000d21, .50, -11, 17);
    [ink(0xe0f8ff, 1) set];
    [stand stroke];
    [body fill];
    [NSGraphicsContext restoreGraphicsState];
    NSGradient *porcelain = [[NSGradient alloc] initWithColors:@[
        ink(0xffffff, 1), ink(0xf2fffe, 1), ink(0xbce3ef, 1)]];
    [porcelain drawInBezierPath:body angle:-66];

    if (!small) {
        [ink(0x103e59, 1) setFill];
        for (int i = 0; i < 3; i++) {
            CGFloat width = i == 0 ? 86 : 128;
            [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(465 - width / 2, 708 - i * 48, width, 21)
                                            xRadius:11 yRadius:11] fill];
        }
    }
    [ink(0x104359, 1) setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(430, 479, 70, 70)] fill];
    [ink(0x26f1ba, 1) setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(442, 491, 46, 46)] fill];

    NSBezierPath *waves = [NSBezierPath bezierPath];
    for (int i = 0; i < 2; i++) {
        NSBezierPath *arc = [NSBezierPath bezierPath];
        [arc appendBezierPathWithArcWithCenter:NSMakePoint(564, small ? 705 : 684) radius:130 + i * 99
                                    startAngle:-29 endAngle:29];
        [waves appendBezierPath:arc];
    }
    waves.lineCapStyle = NSLineCapStyleRound;
    waves.lineWidth = small ? 55 : 44;
    [NSGraphicsContext saveGraphicsState];
    iconShadow(0x28ffd9, .42, 0, 34);
    [ink(0x66ffda, 1) setStroke];
    [waves stroke];
    [NSGraphicsContext restoreGraphicsState];
}

static NSData *png(int pixels) {
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef bitmap = CGBitmapContextCreate(NULL, pixels, pixels, 8, 0, space,
                                                (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(space);
    if (!bitmap) return nil;
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithCGContext:bitmap flipped:NO];
    CGContextScaleCTM(bitmap, pixels / 1024., pixels / 1024.);
    tile();
    microphone(pixels <= 32);
    [NSGraphicsContext restoreGraphicsState];
    CGImageRef image = CGBitmapContextCreateImage(bitmap);
    CGContextRelease(bitmap);
    if (!image) return nil;
    NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithCGImage:image];
    CGImageRelease(image);
    return [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
}

int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc != 2) {
            fprintf(stderr, "Usage: %s output.iconset\n", argv[0]);
            return 2;
        }
        NSURL *dir = [NSURL fileURLWithPath:@(argv[1]) isDirectory:YES];
        NSError *error = nil;
        if (![NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:YES
                                                      attributes:nil error:&error]) {
            NSLog(@"%@", error);
            return 1;
        }
        for (NSNumber *size in @[@16, @32, @128, @256, @512]) {
            for (int scale = 1; scale <= 2; scale++) {
                NSString *name = [NSString stringWithFormat:@"icon_%@x%@%@.png", size, size, scale == 1 ? @"" : @"@2x"];
                NSData *data = png(size.intValue * scale);
                if (![data writeToURL:[dir URLByAppendingPathComponent:name] options:NSDataWritingAtomic error:&error]) {
                    NSLog(@"无法输出 %@ %@", name, error);
                    return 1;
                }
            }
        }
    }
    return 0;
}
