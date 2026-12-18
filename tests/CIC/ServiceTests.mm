#import "Service.hpp"
#include <iostream>

int main(int argc, char** argv) {
    @autoreleasepool {
        if (argc != 3) return 2;
        NSURL* root = [NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]] isDirectory:YES];
        LocalService* owner = [[LocalService alloc] initWithRoot:root];
        LocalService* visitor = [[LocalService alloc] initWithRoot:[root URLByAppendingPathComponent:@"absent"]];
        bool success = false;
        try {
            cic::Client client(std::stoi(argv[2]));
            bool missing = false;
            try { [visitor connect:client]; }
            catch (cic::LaunchProblem p) { missing = p == cic::LaunchProblem::missing; }
            if (!missing) throw std::runtime_error("Missing runtime was not reported");
            auto list = [owner connect:client];
            if (!list.ready.empty()) throw std::runtime_error("Expected setup state");
            [visitor connect:client];
            [visitor shutdown];
            client.catalog(); // A second host must leave the external service alone.
            success = true;
        } catch (const std::exception& e) { std::cerr << e.what() << '\n'; }
          catch (...) { std::cerr << "Unexpected service failure\n"; }
        [owner shutdown];
        return success ? 0 : 1;
    }
}
