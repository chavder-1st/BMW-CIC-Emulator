#include "Capture.inc"

- (void)review {
    [self capture:@"connect"];
    [self other:nil];
    [self input:Input::next];
    [self input:Input::press];
    if (!testing || screen.ticks != 1 || ![screen.headline isEqual:@"OK"]) abort();
    [self capture:@"controls"];
    [window setContentSize:NSMakeSize(920,538)];
    [self found:cic::Catalog{} packages:cic::Packages{{"000003a6","00000417"},"008_090_002"}];
    if (setup.hidden || !primary.enabled || interactive) abort();
    [self capture:@"missing"];
    [self found:cic::Catalog{{"f30-lab","cic-high"},""} packages:std::nullopt];
    if (environments.hidden || environments.numberOfItems != 2 || interactive) abort();
    [self capture:@"select"];
    [window setContentSize:NSMakeSize(1328,676)];
    [self reset:YES];
    [self capture:@"error"];
    state.stringValue = tr(@"RGB-Test   ·   1280 × 480", @"RGB test   ·   1280 × 480");
    state.textColor = color(0x75dfb1);
    secondary.hidden = YES;
    primary.title = tr(@"Trennen", @"Disconnect");
    [self reviewDisplay:@"rgb"];
    if (!secondary.hidden || !setup.hidden || !environments.hidden) abort();
}
