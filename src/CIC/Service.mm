#import "Service.hpp"
#include <chrono>

@implementation LocalService {
    NSURL* directory;
    NSTask* child;
    BOOL closing;
}

- (instancetype)init {
    NSURL* support = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory
                                                        inDomains:NSUserDomainMask].firstObject;
    return [self initWithRoot:[support URLByAppendingPathComponent:@"Chavder CIC Native/IDEmu" isDirectory:YES]];
}

- (instancetype)initWithRoot:(NSURL*)root {
    if ((self = [super init])) directory = root;
    return self;
}

- (BOOL)installed {
    return [NSFileManager.defaultManager isReadableFileAtPath:
        [directory URLByAppendingPathComponent:@"idemu/__main__.py"].path];
}

- (NSTask*)startOnPort:(unsigned short)port {
    @synchronized(self) {
        if (closing) throw cic::LaunchProblem::failed;
        if (child.running) return child;
        if (!self.installed) throw cic::LaunchProblem::missing;

        NSFileManager* fm = NSFileManager.defaultManager;
        NSString* python = @"/opt/homebrew/bin/python3.13";
        if (![fm isExecutableFileAtPath:python]) python = @"/usr/bin/python3";
        NSTask* task = [NSTask new];
        task.executableURL = [NSURL fileURLWithPath:python];
        task.currentDirectoryURL = directory;
        task.arguments = @[@"-E", @"-s", @"-B", @"-m", @"idemu", @"gui", @"--no-browser", @"--port",
                           [@(port) stringValue]];
        NSMutableDictionary* env = [@{@"HOME": NSHomeDirectory(), @"TMPDIR": NSTemporaryDirectory(),
            @"PATH": @"/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin", @"LANG": @"en_US.UTF-8"} mutableCopy];
        NSString* libs = [directory URLByAppendingPathComponent:@"lib"].path;
        if ([fm fileExistsAtPath:libs]) env[@"DYLD_LIBRARY_PATH"] = libs;
        task.environment = env;
        task.standardInput = NSFileHandle.fileHandleWithNullDevice;
        task.standardOutput = NSFileHandle.fileHandleWithNullDevice;
        task.standardError = NSFileHandle.fileHandleWithNullDevice;
        if (![task launchAndReturnError:nil]) throw cic::LaunchProblem::failed;
        child = task;
        return task;
    }
}

- (cic::Catalog)connect:(const cic::Client&)client {
    try {
        return client.catalog();
    } catch (const cic::NoListener&) {
        // Other failures (malformed response, HTTP errors, timeouts) propagate.
    }
    NSTask* task = [self startOnPort:client.port()];
    // A listener can bind before its catalog is usable. Retry transient
    // startup replies only for our own child, never an unrelated service.
    using Clock = std::chrono::steady_clock;
    const auto deadline = Clock::now() + std::chrono::seconds(7);
    while (Clock::now() < deadline) {
        [NSThread sleepForTimeInterval:0.1];
        if (!task.running) throw cic::LaunchProblem::failed;
        try {
            return client.catalog();
        } catch (const std::runtime_error&) {}
    }
    throw cic::LaunchProblem::timeout;
}

- (void)shutdown {
    @synchronized(self) {
        closing = YES;
        if (child.running) [child terminate];
        child = nil;
    }
}
@end
