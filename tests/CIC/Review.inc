// Compiled only by make review. Render our own views, never the desktop.
- (void)capture:(NSString*)name {
    NSView* view = window.contentView;
    [view layoutSubtreeIfNeeded];
    [view displayIfNeeded];
    NSBitmapImageRep* bitmap = [view bitmapImageRepForCachingDisplayInRect:view.bounds];
    [view cacheDisplayInRect:view.bounds toBitmapImageRep:bitmap];
    NSString* file = [NSString stringWithFormat:@"build/cic-review/%@-%@.png", tr(@"de",@"en"),name];
    if (![[bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}]
            writeToFile:file atomically:YES]) abort();
}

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
    cic::Frame frame{1,std::string(cic::frameBytes,'\0')};
    for (int y=0; y<cic::height; ++y)
        for (int x=0; x<cic::width; ++x)
            frame.rgb[3*(cic::width*y+x)+(y<cic::height/2 ? 0 : 2)] = static_cast<char>(255);
    screen.frameImage = imageOf(frame);
    if (!screen.frameImage) abort();
    [screen setNeedsDisplay:YES];
    [self capture:@"rgb"];
}
