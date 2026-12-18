#pragma once
#import "Window.hpp"

// Synthetic inputs and diagnostics are always outside the guest image.
@interface Bench : NSView
@property (copy) void (^sendCommand)(uint8_t);
@property (nonatomic) BOOL ready;
- (void)reset;
- (void)tick;
- (void)report:(const std::string&)line;
- (void)selectPage:(NSInteger)page;
- (void)performAction:(NSInteger)action;
@end
