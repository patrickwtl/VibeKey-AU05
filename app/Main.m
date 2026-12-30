#import <AppKit/AppKit.h>
#import "InputDevice.h"

// Only the two expected input categories reach the interface. Device names,
// paths, identifiers and raw command output are never displayed or logged.
static NSColor *rgb(unsigned value) {
    return [NSColor colorWithSRGBRed:(value >> 16) / 255.0 green:((value >> 8) & 255) / 255.0
                              blue:(value & 255) / 255.0 alpha:1];
}

@interface Panel : NSView
@end
@implementation Panel
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)rect {
    [NSColor.windowBackgroundColor setFill];
    NSRectFill(rect);
    NSBezierPath *band = [NSBezierPath bezierPathWithRoundedRect:NSMakeRect(24, 88, 440, 90)
                                                        xRadius:16 yRadius:16];
    NSGradient *gradient = [[NSGradient alloc] initWithStartingColor:rgb(0x11293f)
                                                        endingColor:rgb(0x096669)];
    [gradient drawInBezierPath:band angle:8];
    // Static decoration. This is never a measured audio level.
    const int bars[] = {7, 12, 8, 19, 28, 12, 20, 43, 56, 26, 14, 21, 38, 16, 9, 20, 29, 12, 7};
    [rgb(0x7ef5d4) setFill];
    for (int i = 0; i < 19; ++i) {
        NSRect r = NSMakeRect(332 + i*6, 133 - bars[i]/2., 3, bars[i]);
        [[NSBezierPath bezierPathWithRoundedRect:r xRadius:1.5 yRadius:1.5] fill];
    }
    [NSColor.separatorColor setFill];
    NSRectFillUsingOperation(NSMakeRect(24, 245, 440, 1), NSCompositingOperationSourceOver);
    NSRectFillUsingOperation(NSMakeRect(24, 377, 440, 1), NSCompositingOperationSourceOver);
}
@end

static NSTextField *label(NSView *parent, NSString *text, NSRect frame, CGFloat size,
                          NSFontWeight weight, NSColor *color) {
    NSTextField *v = [NSTextField labelWithString:text];
    v.frame = frame;
    v.font = [NSFont systemFontOfSize:size weight:weight];
    v.textColor = color;
    [parent addSubview:v];
    return v;
}

static NSButton *button(NSView *parent, NSString *title, NSRect frame, id target, SEL action) {
    NSButton *v = [NSButton buttonWithTitle:title target:target action:action];
    v.frame = frame;
    v.bezelStyle = NSBezelStyleRounded;
    [parent addSubview:v];
    return v;
}

// service.sh accepts a fixed set of operations. Never interpolate shell commands.
static NSString *service(NSString *operation) {
    NSString *path = [NSBundle.mainBundle pathForResource:@"service" ofType:@"sh"];
    if (!path) return nil;
    NSTask *task = [NSTask new];
    task.executableURL = [NSURL fileURLWithPath:@"/bin/sh"];
    task.arguments = @[path, operation];
    NSPipe *pipe = [NSPipe pipe];
    task.standardOutput = pipe;
    task.standardError = NSFileHandle.fileHandleWithNullDevice;
    if (![task launchAndReturnError:nil]) return nil;
    NSData *out = [pipe.fileHandleForReading readDataToEndOfFile];
    [task waitUntilExit];
    if (task.terminationStatus != 0) return nil;
    NSString *result = [[NSString alloc] initWithData:out encoding:NSUTF8StringEncoding];
    return [result stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}

@interface Controller : NSObject <NSApplicationDelegate>
@property NSWindow *window;
@property NSTextField *input, *detail, *status;
@property NSButton *primary, *secondary, *remove, *usb, *builtIn, *refresh;
@property BOOL busy, running, login;
@end

@implementation Controller
- (void)buildPanel {
    self.window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 488, 438)
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable
        backing:NSBackingStoreBuffered defer:NO];
    self.window.releasedWhenClosed = NO;
    self.window.title = @"Vibe Key";
    Panel *p = [[Panel alloc] initWithFrame:NSMakeRect(0, 0, 488, 438)];
    self.window.contentView = p;
    NSImageView *icon = [NSImageView imageViewWithImage:[NSBundle.mainBundle imageForResource:@"VibeKey"]];
    icon.frame = NSMakeRect(17, 10, 67, 67);
    icon.imageScaling = NSImageScaleProportionallyUpOrDown;
    [p addSubview:icon];
    NSColor *main = NSColor.labelColor, *hint = NSColor.secondaryLabelColor;
    label(p, @"Vibe Key", NSMakeRect(91, 17, 242, 30), 22, NSFontWeightBold, main);
    label(p, @"AU05 无线麦克风", NSMakeRect(92, 48, 252, 22), 13, NSFontWeightRegular, hint);
    self.refresh = button(p, @"", NSMakeRect(422, 27, 44, 32), self, @selector(refreshStatus:));
    self.refresh.image = [NSImage imageWithSystemSymbolName:@"arrow.clockwise" accessibilityDescription:@"刷新状态"];
    self.refresh.toolTip = @"刷新系统输入和后台状态";
    label(p, @"当前系统输入", NSMakeRect(44, 104, 220, 22), 13, NSFontWeightMedium, rgb(0xb3e6e4));
    self.input = label(p, @"正在读取…", NSMakeRect(43, 128, 272, 40), 25, NSFontWeightSemibold, NSColor.whiteColor);

    label(p, @"手动切换", NSMakeRect(24, 201, 145, 24), 14, NSFontWeightMedium, main);
    self.usb = button(p, @"AU05", NSMakeRect(216, 192, 98, 38), self, @selector(manual:));
    self.builtIn = button(p, @"内置麦克风", NSMakeRect(321, 192, 147, 38), self, @selector(manual:));
    label(p, @"自动切换", NSMakeRect(24, 262, 100, 25), 14, NSFontWeightMedium, main);
    self.status = label(p, @"正在检查…", NSMakeRect(123, 263, 341, 22), 13, NSFontWeightMedium, hint);
    self.status.alignment = NSTextAlignmentRight;
    self.detail = label(p, @"", NSMakeRect(24, 291, 444, 26), 13, NSFontWeightRegular, hint);
    self.primary = button(p, @"启用并登录自启", NSMakeRect(19, 319, 222, 38), self, @selector(primaryAction:));
    self.secondary = button(p, @"仅本次运行", NSMakeRect(245, 319, 224, 38), self, @selector(secondaryAction:));
    self.remove = button(p, @"卸载后台服务…", NSMakeRect(325, 391, 144, 30), self, @selector(removeService:));
    self.remove.bordered = NO;
    self.remove.font = [NSFont systemFontOfSize:12];
    label(p, @"关闭窗口不会停止已启用的服务。", NSMakeRect(24, 396, 294, 23), 12, NSFontWeightRegular, hint);
    [self.window center];
}

- (void)showInput:(enum Kind)selected available:(BOOL)available {
    self.input.stringValue = !available ? @"请检查接收器和内置输入" :
        selected == AU05 ? @"AU05" : selected == BUILTIN ? @"内置麦克风" : @"其他麦克风";
    self.input.font = [NSFont systemFontOfSize:available ? 25 : 19 weight:NSFontWeightSemibold];
    self.usb.enabled = !self.busy && available && selected != AU05;
    self.builtIn.enabled = !self.busy && (!available || selected != BUILTIN);
    self.detail.stringValue = available && selected == OTHER
        ? @"已保留其他麦克风。选回 AU05 或内置麦克风即可继续自动切换。"
        : @"接收器保持插入。开机选 AU05，关机恢复内置麦克风。";
}

- (void)showState:(NSString *)state {
    self.running = [state hasPrefix:@"running "] || [state hasPrefix:@"waiting "];
    self.login = [state hasSuffix:@" login"];
    NSString *activity = [state hasPrefix:@"waiting "] ? @"正在启动" : self.running ? @"运行中" : @"已停止";
    self.status.stringValue = state ? [activity stringByAppendingString:self.login ? @" · 登录自启" : @" · 未设自启"] : @"无法读取后台状态";
    self.status.textColor = self.running ? [NSColor colorWithName:nil dynamicProvider:^NSColor *(NSAppearance *a) {
        NSString *best = [a bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]];
        return [best isEqualToString:NSAppearanceNameDarkAqua] ? rgb(0x6fe4c4) : rgb(0x08725b);
    }] : NSColor.secondaryLabelColor;
    self.primary.title = self.running ? @"停止运行" : self.login ? @"恢复运行" : @"启用并登录自启";
    self.secondary.title = self.running ? (self.login ? @"关闭登录自启" : @"开启登录自启")
                                        : (self.login ? @"仅本次运行并取消自启" : @"仅本次运行");
    self.primary.bezelColor = self.running ? nil : NSColor.controlAccentColor;
    self.primary.enabled = self.secondary.enabled = self.remove.enabled = (state != nil);
    self.refresh.enabled = YES;
}

- (void)run:(NSString *)operation input:(enum Kind)requested {
    if (self.busy) return;
    self.busy = YES;
    for (NSButton *b in @[self.primary,self.secondary,self.remove,self.usb,self.builtIn,self.refresh])
        b.enabled = NO;
    self.status.stringValue = @"正在更新…";
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BOOL ok = !operation || service(operation) != nil;
        if (requested != OTHER) ok = select_input(requested, 0) == 0;
        NSString *state = service(@"state");
        enum Kind selected = OTHER;
        BOOL available = check_pair(&selected);
        dispatch_async(dispatch_get_main_queue(), ^{
            self.busy = NO;
            [self showState:state];
            [self showInput:selected available:available];
            if (!ok) {
                NSAlert *error = [NSAlert new];
                error.messageText = requested == OTHER ? @"未能完成后台操作" : @"未能切换麦克风";
                error.informativeText = requested == OTHER
                    ? @"请检查系统设置中的登录项与后台项目，确认没有同名任务，再点刷新。"
                    : @"请确认目标麦克风在系统设置中可用，并且没有连接多个同名设备。";
                [error beginSheetModalForWindow:self.window completionHandler:nil];
            }
        });
    });
}

- (void)primaryAction:(id)sender { [self run:self.running ? @"stop" : @"install" input:OTHER]; }
- (void)secondaryAction:(id)sender {
    [self run:self.running && !self.login ? @"install" : @"start" input:OTHER];
}
- (void)manual:(id)sender { [self run:nil input:sender == self.usb ? AU05 : BUILTIN]; }
- (void)refreshStatus:(id)sender { [self run:nil input:OTHER]; }
- (void)removeService:(id)sender {
    NSAlert *alert = [NSAlert new];
    alert.messageText = @"卸载 Vibe Key 后台服务？";
    alert.informativeText = @"停止自动切换并移除登录配置和后台程序。当前输入和管理应用会保留。";
    [alert addButtonWithTitle:@"取消"];
    [alert addButtonWithTitle:@"卸载"];
    [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response) {
        if (response == NSAlertSecondButtonReturn) [self run:@"uninstall" input:OTHER];
    }];
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    [self buildPanel];
    [self.window makeKeyAndOrderFront:nil];
    [self refreshStatus:nil];
    [NSTimer scheduledTimerWithTimeInterval:2 repeats:YES block:^(NSTimer * __unused timer) {
        if (self.busy || !(self.window.occlusionState & NSWindowOcclusionStateVisible)) return;
        enum Kind selected = OTHER;
        BOOL available = check_pair(&selected);
        [self showInput:selected available:available];
    }];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender { return YES; }
@end

int main(void) {
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        __attribute__((objc_precise_lifetime)) Controller *controller = [Controller new];
        app.delegate = controller;
        NSMenu *menu = [NSMenu new];
        NSMenuItem *root = [menu addItemWithTitle:@"Vibe Key" action:nil keyEquivalent:@""];
        NSMenu *commands = [NSMenu new];
        [commands addItemWithTitle:@"关于 Vibe Key" action:@selector(orderFrontStandardAboutPanel:) keyEquivalent:@""];
        [commands addItemWithTitle:@"关闭窗口" action:@selector(performClose:) keyEquivalent:@"w"];
        [commands addItemWithTitle:@"退出 Vibe Key" action:@selector(terminate:) keyEquivalent:@"q"];
        root.submenu = commands;
        app.mainMenu = menu;
        [app run];
    }
    return 0;
}
