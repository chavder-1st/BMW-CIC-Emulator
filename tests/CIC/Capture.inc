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

// Verify native resolution, channel order, focus layout and recovery without showing a save panel.
- (void)reviewDisplay:(NSString*)name {
    NSMenu* menu = [NSApp.mainMenu itemWithTitle:@"Display"].submenu;
    NSMenuItem* save = [menu itemAtIndex:0];
    NSMenuItem* focus = [menu itemAtIndex:1];
    if (!save || !focus || [self validateMenuItem:save] || [self validateMenuItem:focus] || [screen displayPNG]) abort();
    if (imageOf(cic::Frame{1,"short"})) abort();
    cic::Frame frame{1,std::string(cic::frameBytes,'\0')};
    for (int y=0; y<cic::height; ++y)
        for (int x=0; x<cic::width; ++x)
            frame.rgb[3*(cic::width*y+x)+(y<cic::height/2 ? 0 : 2)] = static_cast<char>(255);
    screen.frameImage = imageOf(frame);
    if (![self validateMenuItem:save] || ![self validateMenuItem:focus]) abort();
    [screen setNeedsDisplay:YES];
    [self capture:name];
    NSRect normal = screen.frame;
    [self setDisplayOnly:YES];
    for (NSView* view in window.contentView.subviews)
        if (view.hidden != (view != screen)) abort();
    if (NSWidth(screen.frame) <= NSWidth(normal) || screen.layer.cornerRadius != 0) abort();
    NSData* png = [screen displayPNG];
    if (!png || ![self validateMenuItem:focus] || focus.state != NSControlStateValueOn) abort();
    [self setDisplayOnly:NO];
    if (!NSEqualRects(normal,screen.frame) || primary.hidden) abort();
    [self setDisplayOnly:YES];
    screen.frameImage = nil;
    if (primary.hidden || [self validateMenuItem:focus] || focus.state != NSControlStateValueOff) abort();
    NSBitmapImageRep* decoded = [[NSBitmapImageRep alloc] initWithData:png];
    if (decoded.pixelsWide != cic::width || decoded.pixelsHigh != cic::height) abort();
    NSUInteger pixel[4] = {};
    [decoded getPixel:pixel atX:0 y:0];
    if (pixel[0] != 255 || pixel[1] || pixel[2]) abort();
    [decoded getPixel:pixel atX:cic::width-1 y:cic::height-1];
    if (pixel[0] || pixel[1] || pixel[2] != 255) abort();
}
