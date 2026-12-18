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
