#include "Capture.inc"

- (void)review {
    [self prepare];
    if (engine || interactive || !primary.enabled) abort();
    [self capture:@"lab-start"];
    [window setContentSize:NSMakeSize(920,538)];
    [self event:std::string("!FileNotFoundError")];
    if (!failed || interactive || !primary.enabled) abort();
    [self capture:@"lab-missing"];
    [self prepare];
    if (failed || display || phase) abort();
    [self event:std::string("/private/tmp/chavder-cic-../outside")];
    if (display) abort();
    [self event:std::string("6")];
    if (phase != 6 || interactive) abort();
    [self event:std::string("!ValueError")];
    [self capture:@"lab-checksum"];
}
