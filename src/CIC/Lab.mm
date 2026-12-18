#import "Window.hpp"
#include "LabFrame.hpp"
#import "Bench.hpp"
#include <fcntl.h>
#include <signal.h>
#include <unistd.h>

// This target owns one disposable guest. It never contacts an IDEmu service.
@interface Lab : CICWindow {
    NSTask* engine;
    Bench* bench;
    NSTimeInterval lastTick;
    NSFileHandle *input, *status;
    NSTimer* timer;
    NSString* display;
    std::string pending;
    int64_t frameID;
    int phase;
    NSTimeInterval started;
    BOOL restarting, failed;
}
@end

@implementation Lab
- (CGFloat)extraHeight { return 188; }

- (void)applicationDidFinishLaunching:(NSNotification*)notification {
    [self buildWindow:@"Chavder CIC Lab"];
    ((Key*)primary).accent = NO;
    bench = [[Bench alloc] initWithFrame:NSMakeRect(24,60,NSWidth(window.contentView.bounds)-48,176)];
    bench.autoresizingMask = NSViewWidthSizable;
    [window.contentView addSubview:bench];
    __weak Lab* weakSelf = self;
    bench.sendCommand = ^(uint8_t command) { [weakSelf sendByte:command]; };
    lastTick = NSProcessInfo.processInfo.systemUptime;
#ifdef CIC_REVIEW
    [self review];
    [NSApp terminate:nil];
#else
    [self boot];
    timer = [NSTimer scheduledTimerWithTimeInterval:0.065 target:self selector:@selector(poll:) userInfo:nil repeats:YES];
    [self showWindow];
#endif
}

- (void)error:(NSString*)msg {
    failed = YES;
    bench.ready = NO;
    [self enable:NO];
    state.stringValue = tr(@"Offline    ·    Angehalten", @"Offline    ·    Stopped");
    screen.frameImage = nil;
    screen.headline = tr(@"CIC ist angehalten", @"CIC stopped");
    screen.hint = msg;
    [screen setNeedsDisplay:YES];
    primary.enabled = YES;
    primary.title = tr(@"Erneut starten", @"Try again");
}

- (void)prepare {
    [bench reset];
    [self enable:NO];
    primary.enabled = YES;
    primary.title = tr(@"Neu starten", @"Restart");
    screen.frameImage = nil;
    screen.headline = tr(@"CIC startet", @"Starting CIC");
    screen.hint = tr(@"Das System lädt eine Arbeitskopie vom Mac.\nDer Start kann einige Minuten dauern.",
                     @"Loading a temporary copy from this Mac.\nStartup can take a few minutes.");
    [screen setNeedsDisplay:YES];
    started = NSProcessInfo.processInfo.systemUptime;
    state.stringValue = tr(@"Offline    ·    Prüfe Systemdateien", @"Offline    ·    Checking files");
    failed = restarting = NO;
    phase = 0;
    wheel = 0;
    frameID = -1;
    display = nil;
    pending.clear();
}

- (void)boot {
    [self prepare];
    NSString* file = [NSBundle.mainBundle pathForResource:@"cic-lab" ofType:@"py"];
    if (!file) {
        [self error:tr(@"Öffne die vollständige App aus dem Ordner dist.", @"Open the complete app in dist.")];
        return;
    }
    NSPipe* control = [NSPipe pipe];
    NSPipe* events = [NSPipe pipe];
    input = control.fileHandleForWriting;
    status = events.fileHandleForReading;
    fcntl(status.fileDescriptor, F_SETFL, O_NONBLOCK);
    fcntl(input.fileDescriptor, F_SETFL, O_NONBLOCK);
    engine = [NSTask new];
    NSString* python = @"/opt/homebrew/bin/python3.13";
    if (![NSFileManager.defaultManager isExecutableFileAtPath:python]) python = @"/usr/bin/python3";
    engine.executableURL = [NSURL fileURLWithPath:python];
    engine.arguments = @[@"-I", @"-B", file];
    engine.environment = @{@"HOME": NSHomeDirectory(), @"PATH": @"/usr/bin:/bin", @"LANG": @"en_US.UTF-8"};
    engine.standardInput = control;
    engine.standardOutput = events;
    engine.standardError = NSFileHandle.fileHandleWithNullDevice;
    if (![engine launchAndReturnError:nil]) {
        engine = nil;
        [self error:tr(@"Prüfe die lokale Python-Installation.", @"Check the local Python installation.")];
    }
}

- (void)action:(id)sender {
    if (!engine.running) { [self boot]; return; }
    restarting = YES;
    primary.enabled = NO;
    [self enable:NO];
    state.stringValue = tr(@"Arbeitskopie wird geschlossen …", @"Closing temporary copy …");
    [input closeAndReturnError:nil];
}

- (void)event:(const std::string&)line {
    if (!line.empty() && (line[0] == 'v' || line[0] == '@' || line[0] == '+' || line[0] == '-')) { [bench report:line]; return; }
    const std::string prefix = "/private/tmp/chavder-cic-";
    if (!display && line.rfind(prefix,0) == 0 && line.size() > prefix.size() && line.size() < 96 &&
        line.find_first_not_of("abcdefghijklmnopqrstuvwxyz_0123456789",prefix.size()) == std::string::npos) {
        display = [[NSString stringWithUTF8String:line.c_str()] stringByAppendingPathComponent:@"frame.rgb"];
    } else if (line.size() == 1 && line[0] >= '1' && line[0] <= '6') {
        phase = line[0] - '0';
    } else if (line == "!TimeoutError") {
        [self error:tr(@"Das Menü reagiert nicht. Versuche einen Neustart.", @"The menu timed out. Try restarting.")];
    } else if (line == "!ValueError") {
        [self error:tr(@"Prüfe die Pfade und Prüfsummen in CIC-Lab/lab.json.",
                       @"Check the paths and checksums in CIC-Lab/lab.json.")];
    } else if (line == "!FileNotFoundError") {
        [self error:tr(@"Prüfe CIC-Lab/lab.json, die lokalen Dateien und IDEmu.",
                       @"Check CIC-Lab/lab.json, the local files and IDEmu.")];
    }
}

- (void)poll:(NSTimer*)unused {
    const NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (now - lastTick >= 1.0) {
        [bench tick];
        lastTick += floor(now - lastTick);
    }
    bench.ready = interactive && !restarting;
    if (!engine) return;
    if (restarting) {
        if (!engine.running) [self boot];
        return;
    }
    char items[512];
    const ssize_t n = read(status.fileDescriptor,items,sizeof(items));
    if (n > 0) pending.append(items,n);
    size_t i;
    while ((i = pending.find('\n')) != std::string::npos) {
        [self event:pending.substr(0,i)];
        pending.erase(0,i+1);
    }
    if (pending.size() > 512) pending.clear();
    if (!engine.running) {
        engine = nil;
        if (!failed) [self error:tr(@"Prüfe die lokale CIC-Umgebung und starte erneut.",
                                    @"Check your local CIC environment and try again.")];
        return;
    }
    if (failed) return;
    const auto elapsed = NSProcessInfo.processInfo.systemUptime - started;
    NSArray* steps = @[tr(@"Dateien und QNX", @"Files and QNX"), tr(@"Systemstart", @"Starting system"),
                       tr(@"Dienste starten", @"Starting services"), tr(@"Oberfläche startet", @"Starting display"),
                       tr(@"Menü wird geladen", @"Loading menu"), tr(@"iDrive wird verbunden", @"Connecting iDrive"),
                       tr(@"iDrive bereit", @"iDrive ready")];
    NSString* secs = phase < 6 ? [NSString stringWithFormat:@"    ·    %.0f s",floor(elapsed)] : @"";
    state.stringValue = [NSString stringWithFormat:@"Offline    ·    %@%@",steps[phase],secs];
    if (!screen.frameImage && screen.ticks != (NSInteger)(elapsed*4)) {
        screen.ticks = (NSInteger)(elapsed*4);
        [screen setNeedsDisplay:YES];
    }
    if (!display) return;
    auto frame = cic::readLabFrame(display.fileSystemRepresentation,frameID);
    if (frame) {
        frameID = frame->sequence;
        if (screen.frameImage || frame->rgb.find_first_not_of('\0') != std::string::npos) {
            screen.frameImage = imageOf(*frame);
            [screen setNeedsDisplay:YES];
        }
    }
    if (!interactive && phase == 6 && screen.frameImage) [self enable:YES];
}

- (void)input:(cic::Input)button {
    if (!interactive || !engine.running) return;
    [self sendByte:static_cast<uint8_t>(button)];
}

- (void)sendByte:(uint8_t)c {
    if (!interactive || !engine.running || restarting) return;
    if (write(input.fileDescriptor,&c,1) != 1 && errno != EAGAIN) [self enable:NO];
}

- (void)applicationWillTerminate:(NSNotification*)notification {
    [timer invalidate];
    [input closeAndReturnError:nil]; // EOF tells the helper to reap its guest and remove its working copy.
}
#ifdef CIC_REVIEW
#include "../../tests/CIC/LabReview.inc"
#endif
@end

int main() {
    @autoreleasepool {
        signal(SIGPIPE,SIG_IGN);
        NSApplication* app = NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyRegular];
        __attribute__((objc_precise_lifetime)) Lab* delegate = [Lab new];
        app.delegate = delegate;
        [app run];
    }
    return 0;
}
