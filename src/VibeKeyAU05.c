#include "Receiver.h"
#include "InputDevice.h"
#include "LinkEvents.h"
#include <sys/file.h>
#include <sys/wait.h>
#include <sys/param.h>
#include <errno.h>
#include <spawn.h>
#include <time.h>
extern char **environ;

typedef struct {
    Decoder decoder;
    int removed, calibrating;
    enum Link observed;
    unsigned count;
    uint8_t buffer[64];
} Session;

static int route(enum Link event) {
    int status = select_input(event == LINK_UP ? AU05 : BUILTIN, 1);
    if (status == 5) puts("保留手动选择的麦克风。");
    if (!status) puts(event == LINK_UP ? "已确认默认输入为 AU05。" : "已确认默认输入为内置麦克风。");
    return status;
}

static void receive(void *ctx, IOReturn result, void *sender, IOHIDReportType type,
                    uint32_t rid, uint8_t *data, CFIndex len) {
    (void)sender;
    Session *session = ctx;
    if (result || session->removed || type != kIOHIDReportTypeInput || rid != 0x55 ||
        len != 64 || data[0] != 0x55) return;
    double now = clock_gettime_nsec_np(CLOCK_MONOTONIC) / 1e9;
    enum Link event = decode(&session->decoder, data, len, now);
    if (session->calibrating) {
        if (event) {
            session->count++;
            session->observed = event;
        }
    } else if (event) {
        int result = route(event);
        if (result && result != 5) session->decoder.last = UNKNOWN;
    }
}

static void detach(void *ctx, IOReturn result, void *sender) {
    (void)result; (void)sender;
    ((Session *)ctx)->removed = 1;
    CFRunLoopStop(CFRunLoopGetCurrent());
}

// Keep processing AU05 reports while the user operates the physical switch.
static int calibrate(Session *session) {
    enum Kind initial;
    if (!check_pair(&initial) || initial == OTHER) {
        puts("无法确认两只输入设备或正在使用其他麦克风。停止试用。");
        return 0;
    }
    puts("已核对 AU05 和内置麦克风。每步匹配且确认后试切输入。");
    session->calibrating = 1;
    for (int i = 0; i < 2; i++) {
        session->count = 0;
        session->observed = UNKNOWN;
        const char *action = i % 2 ? "打开话筒，等连接成功" : "关闭话筒，等连接断开";
        printf("第 %d/2 步　%s。\n", i + 1, action);
        char script[1024];
        snprintf(script, sizeof script,
            "set r to display dialog \"%s。灯稳定后点击确认。若事件匹配，系统将切换到%s。请保持状态直到下一步。\" "
            "buttons {\"停止\", \"确认\"} default button \"确认\" with title \"Vibe Key · 试用验证 %d / 2\" giving up after 180",
            action, i ? "AU05" : "内置麦克风", i + 1);
        char *args[] = {"/usr/bin/osascript", "-e", script,
            "-e", "if gave up of r then error number -128",
            "-e", "if button returned of r is not \"确认\" then error number -128", NULL};
        pid_t child;
        if (posix_spawn(&child, args[0], NULL, NULL, args, environ)) return 0;
        int status = 0;
        for (;;) {
            CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.1, false);
            pid_t rc = waitpid(child, &status, WNOHANG);
            if (rc == child) break;
            if (rc == -1 && errno != EINTR) return 0;
            if (session->removed) {
                kill(child, SIGTERM);
                waitpid(child, NULL, 0);
                return 0;
            }
        }
        if (!WIFEXITED(status) || WEXITSTATUS(status)) return 0;
        CFRunLoopRunInMode(kCFRunLoopDefaultMode, 2.5, false);
        if (session->removed || session->count != 1 || session->observed != (i ? LINK_UP : LINK_DOWN)) {
            puts("本步事件不符，已停止，本步未切换。");
            return 0;
        }
        enum Kind selected;
        if (!check_pair(&selected) || selected != (i ? BUILTIN : initial)) {
            puts("期间输入已变化，停止试用。");
            return 0;
        }
        if (route(session->observed)) return 0;
    }
    session->calibrating = 0;
    puts("试用中。Control+C 停止，保留当前输入。");
    return 1;
}

static int lock_instance(void) {
    char path[MAXPATHLEN];
    size_t n = confstr(_CS_DARWIN_USER_TEMP_DIR, path, sizeof path);
    if (!n || n >= sizeof path ||
        strlcat(path, "/local.vibekey.au05.lock", sizeof path) >= sizeof path) return -1;
    int fd = open(path, O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0 || flock(fd, LOCK_EX | LOCK_NB)) return -1;
    return fd;
}

int main(int argc, char **argv) {
    setbuf(stdout, NULL);
    int trial = argc == 2 && !strcmp(argv[1], "trial");
    if (!trial && (argc != 2 || strcmp(argv[1], "watch"))) return 1;
    int fd = lock_instance();
    if (fd < 0) {
        fputs("已有实例运行或无法取得运行锁。\n", stderr);
        return 2;
    }
    for (;;) {
        IOHIDDeviceRef device = find_vendor();
        if (!device || IOHIDDeviceOpen(device, kIOHIDOptionsTypeNone)) {
            if (device) CFRelease(device);
            if (trial) { puts("无法打开唯一的 AU05 厂商接口。"); return 3; }
            sleep(5);
            continue;
        }
        Session session = {0};
        IOHIDDeviceRegisterInputReportCallback(device, session.buffer, sizeof session.buffer, receive, &session);
        IOHIDDeviceRegisterRemovalCallback(device, detach, &session);
        IOHIDDeviceScheduleWithRunLoop(device, CFRunLoopGetCurrent(), kCFRunLoopDefaultMode);
        puts("已连接 AU05 厂商接口，等待开关事件。");
        int ok = !trial || calibrate(&session);
        if (ok) {
            while (!session.removed)
                CFRunLoopRunInMode(kCFRunLoopDefaultMode, 3600, false);
        }
        IOHIDDeviceUnscheduleFromRunLoop(device, CFRunLoopGetCurrent(), kCFRunLoopDefaultMode);
        IOHIDDeviceClose(device, kIOHIDOptionsTypeNone);
        CFRelease(device);
        if (trial) return ok ? 0 : 4;
        sleep(1);
    }
}
