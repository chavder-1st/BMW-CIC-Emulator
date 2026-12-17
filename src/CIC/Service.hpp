#pragma once
#import <Foundation/Foundation.h>
#include "Client.hpp"

namespace cic {
enum class LaunchProblem { missing, failed, timeout };
}

// Only owns processes launched by this instance. Never stop an external IDEmu.
@interface LocalService : NSObject
- (instancetype)initWithRoot:(NSURL*)root;
- (BOOL)installed;
- (cic::Catalog)connect:(const cic::Client&)client;
- (void)shutdown;
@end
