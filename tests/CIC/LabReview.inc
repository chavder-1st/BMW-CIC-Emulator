#include "Capture.inc"

- (void)review {
    [self prepare];
    if (engine || interactive || !primary.enabled) abort();
    [self capture:@"lab-start"];
    [self event:std::string("@245,36,1,1,1,90,3,138")];
    [self capture:@"lab-gps"];
    __block uint8_t lastCommand = 0;
    bench.sendCommand = ^(uint8_t code) { lastCommand = code; };
    bench.ready = YES;
    [bench selectPage:1];
    [bench performAction:2];
    if (lastCommand != 28) abort();
    [self event:std::string("+power")];
    lastCommand = 0;
    [bench performAction:2];
    if (lastCommand != 0) abort();
    [self capture:@"lab-vehicle"];
    [bench selectPage:2];
    for (int i = 0; i < 3; ++i) [bench performAction:0];
    [bench tick];
    [self capture:@"lab-phone"];
    [window setContentSize:NSMakeSize(920,538+self.extraHeight)];
    [bench selectPage:3];
    [bench performAction:0];
    [bench tick]; [bench tick];
    if (lastCommand != 26) abort();
    [self capture:@"lab-service"];
    [bench performAction:0];
    if (lastCommand != 27) abort();
    [bench selectPage:4];
    [self capture:@"lab-carplay"];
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
