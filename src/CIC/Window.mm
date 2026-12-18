#import "Window.hpp"

using cic::Input;

NSString* tr(NSString* de, NSString* en) {
    return [NSLocale.preferredLanguages.firstObject hasPrefix:@"de"] ? de : en;
}

NSColor* color(int rgb) {
    return [NSColor colorWithSRGBRed:((rgb >> 16) & 255) / 255.0 green:((rgb >> 8) & 255) / 255.0
                                blue:(rgb & 255) / 255.0 alpha:1];
}

NSTextField* label(CGFloat size, NSFontWeight weight, int rgb, NSString* title) {
    NSTextField* field = [NSTextField labelWithString:title];
    field.font = [NSFont systemFontOfSize:size weight:weight];
    field.textColor = color(rgb);
    field.lineBreakMode = NSLineBreakByTruncatingTail;
    return field;
}

NSImage* imageOf(const cic::Frame& frame) {
    NSBitmapImageRep* bitmap = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:nullptr
        pixelsWide:cic::width pixelsHigh:cic::height bitsPerSample:8 samplesPerPixel:3
        hasAlpha:NO isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:cic::width*3 bitsPerPixel:24];
    if (!bitmap.bitmapData) return nil;
    memcpy(bitmap.bitmapData, frame.rgb.data(), cic::frameBytes);
    NSImage* image = [[NSImage alloc] initWithSize:NSMakeSize(cic::width, cic::height)];
    [image addRepresentation:bitmap];
    return image;
}

@interface Background : NSView
@end
@implementation Background
- (BOOL)isOpaque { return YES; }
- (void)drawRect:(NSRect)dirty {
    [color(0x101217) setFill];
    NSRectFill(dirty);
}
@end

@implementation Key
- (void)drawRect:(NSRect)dirty {
    bool active = self.enabled && self.highlighted;
    const auto base = self.accent ? (active ? 0xf98c49 : 0xffaa70) :
        (active ? 0x44576a : self.enabled ? 0x28323d : 0x1c222b);
    const auto ink = self.accent ? 0x1b1715 : self.enabled ? 0xe7edf4 : 0x8894a4;
    NSBezierPath* bezel = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds,3,1)
                                                         xRadius:8 yRadius:8];
    [color(base) setFill];
    [bezel fill];
    NSDictionary* attrs = @{NSFontAttributeName:self.font,NSForegroundColorAttributeName:color(ink)};
    NSSize size = [self.title sizeWithAttributes:attrs];
    [self.title drawAtPoint:NSMakePoint(round((NSWidth(self.bounds)-size.width)/2),
                                        round((NSHeight(self.bounds)-size.height)/2))
             withAttributes:attrs];
}
@end

// This is the host's setup panel. Only RGB data from a validated CIC guest
// can replace it. There are no host-rendered BMW menus.

@implementation Panel
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirty {
    NSRect b = self.bounds;
    [color(0x020304) setFill];
    NSRectFill(b);
    if (_frameImage) {
        [_frameImage drawInRect:b fromRect:NSZeroRect operation:NSCompositingOperationCopy
                      fraction:1 respectFlipped:YES hints:nil];
        return;
    }
    const CGFloat scale = NSWidth(b) / 1280;
    NSAffineTransform* transform = [NSAffineTransform transform];
    [transform scaleBy:scale];
    [transform concat];
    NSGradient* gradient = [[NSGradient alloc] initWithStartingColor:color(0x10151d) endingColor:color(0x172431)];
    [gradient drawInRect:NSMakeRect(0,0,1280,480) angle:0];
    const NSPoint hub = {1020,240};
    for (int i = 0; i < 96; ++i) {
        const CGFloat angle = (i - 24) * M_PI / 48;
        const bool active = i == ((_ticks % 96 + 96) % 96);
        NSBezierPath* p = [NSBezierPath bezierPath];
        CGFloat radius = active ? 137 : (i%4 == 0 ? 146 : 156);
        [p moveToPoint:NSMakePoint(hub.x+radius*cos(angle), hub.y+radius*sin(angle))];
        [p lineToPoint:NSMakePoint(hub.x+165*cos(angle), hub.y+165*sin(angle))];
        [(active ? color(0xff9a50) : color(i%4 == 0 ? 0x8296a8 : 0x44576b)) setStroke];
        p.lineWidth = active ? 5 : 2;
        [p stroke];
    }
    for (int radius : {112, 121}) {
        [color(0x364b5c) setStroke];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(hub.x-radius,hub.y-radius,2*radius,2*radius)] stroke];
    }
    auto write = ^(NSString* text, NSRect r, CGFloat size, NSFontWeight weight, int rgb, bool center) {
        NSMutableParagraphStyle* style = [NSMutableParagraphStyle new];
        style.lineSpacing = 7;
        if (center) style.alignment = NSTextAlignmentCenter;
        [text drawInRect:r withAttributes:@{NSFontAttributeName:[NSFont systemFontOfSize:size weight:weight],
            NSForegroundColorAttributeName:color(rgb), NSParagraphStyleAttributeName:style}];
    };
    write(@"CIC", NSMakeRect(920,203,200,50), 38, NSFontWeightBold, 0xf1f6fc, true);
    write(@"HIGH", NSMakeRect(920,253,200,28), 16, NSFontWeightSemibold, 0x9cafbf, true);
    write(@"BMW  /  CIC PROFESSIONAL", NSMakeRect(76,89,670,28), 18, NSFontWeightSemibold, 0xff9a50, false);
    write(_headline ?: @"", NSMakeRect(74,138,730,108), 42, NSFontWeightSemibold, 0xf2f6fa, false);
    write(_hint ?: @"", NSMakeRect(77,254,715,145), 23, NSFontWeightRegular, 0xb9c9d8, false);
    write(@"SH7785     /     QNX     /     1280 × 480", NSMakeRect(77,398,715,32), 17, NSFontWeightMedium, 0x91a9be, false);
}
@end

@implementation CICWindow
- (CGFloat)extraHeight { return 0; }

- (void)buildWindow:(NSString*)title {
    const CGFloat extra = self.extraHeight;
    [NSApp setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua]];
    NSMenu* menu = [NSMenu new];
    NSMenuItem* app = [menu addItemWithTitle:@"" action:nil keyEquivalent:@""];
    app.submenu = [NSMenu new];
    [app.submenu addItemWithTitle:tr(@"Beenden", @"Quit") action:@selector(terminate:) keyEquivalent:@"q"];
    NSApp.mainMenu = menu;
    window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,1064,592+extra)
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable |
            NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
    window.delegate = self;
    window.title = title;
    window.releasedWhenClosed = NO;
    window.contentMinSize = NSMakeSize(920, 538+extra);
    window.backgroundColor = color(0x101217);
    window.contentView = [[Background alloc] initWithFrame:window.contentView.bounds];
    auto add = ^(NSView* view) { [window.contentView addSubview:view]; };
    NSTextField* brand = label(18,NSFontWeightSemibold,0xf6f7fa,title);
    brand.frame = NSMakeRect(26,546+extra,170,26);
    brand.autoresizingMask = NSViewMinYMargin;
    add(brand);
    state = label(13,NSFontWeightMedium,0xb7c7d7,@"");
    state.alignment = NSTextAlignmentRight;
    add(state);
    screen = [Panel new];
    screen.wantsLayer = YES;
    screen.layer.cornerRadius = 12;
    screen.layer.masksToBounds = YES;
    add(screen);
    primary = [Key buttonWithTitle:@"" target:self action:@selector(action:)];
    ((Key*)primary).accent = YES;
    primary.font = [NSFont systemFontOfSize:14 weight:NSFontWeightSemibold];
    add(primary);
    controls = [NSMutableArray new];
    NSArray* titles = @[@"MENU",@"BACK",@"OPTION",@"MEDIA",@"RADIO",@"TEL",@"NAV",
                        @"OK",@"↑",@"↓",@"←",@"→",@"−",@"+"];
    NSArray* hints = @[@"M",@"Esc",@"O",@"D",@"R",@"T",@"N",@"↩",@"⇧ ↑",@"⇧ ↓",@"←",@"→",@"↑",@"↓"];
    for (NSUInteger i = 0; i < titles.count; ++i) {
        NSButton* key = [Key buttonWithTitle:titles[i] target:self action:@selector(button:)];
        key.tag = i+1;
        key.toolTip = hints[i];
        key.font = [NSFont systemFontOfSize:i > 7 ? 16 : 11 weight:NSFontWeightSemibold];
        [controls addObject:key];
        add(key);
    }
    NSTextField* help = label(12,NSFontWeightRegular,0x93a3b5,
        tr(@"↑ ↓ Drehen    ↵ OK    ← → Kippen    Esc Zurück    M Menü",
           @"↑ ↓ Rotate    ↵ OK    ← → Tilt    Esc Back    M Menu"));
    help.frame = NSMakeRect(26,15,365,20);
    add(help);
    [self layoutControls];
    [window center];
}

- (void)showWindow {
    [window makeKeyAndOrderFront:nil];
    if (@available(macOS 14.0, *)) [NSApp activate];
    else [NSApp activateIgnoringOtherApps:YES];
    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown|NSEventMaskScrollWheel
        handler:^NSEvent*(NSEvent* event) {
            if (event.window != self->window || !self->interactive ||
                (event.modifierFlags & (NSEventModifierFlagCommand|NSEventModifierFlagOption|NSEventModifierFlagControl)))
                return event;
            if (event.type == NSEventTypeScrollWheel) {
                if (event.momentumPhase != NSEventPhaseNone) return nil;
                self->wheel += event.scrollingDeltaY;
                if (fabs(self->wheel) >= (event.hasPreciseScrollingDeltas ? 14 : 1)) {
                    [self input:self->wheel < 0 ? Input::next : Input::previous];
                    self->wheel = 0;
                }
                return nil;
            }
            NSString* text = event.charactersIgnoringModifiers.lowercaseString;
            if (!text.length) return event;
            const bool shift = event.modifierFlags & NSEventModifierFlagShift;
            switch ([text characterAtIndex:0]) {
                case NSUpArrowFunctionKey: [self input:shift ? Input::up : Input::previous]; break;
                case NSDownArrowFunctionKey: [self input:shift ? Input::down : Input::next]; break;
                case NSLeftArrowFunctionKey: [self input:Input::left]; break;
                case NSRightArrowFunctionKey: [self input:Input::right]; break;
                case 13: [self input:Input::press]; break;
                case 27: [self input:Input::back]; break;
                case 'm': [self input:Input::menu]; break;
                case 'o': [self input:Input::option]; break;
                case 'n': [self input:Input::navigation]; break;
                case 'd': [self input:Input::media]; break;
                case 't': [self input:Input::phone]; break;
                case 'r': [self input:Input::radio]; break;
                default: return event;
            }
            return nil;
        }];
}

- (void)windowDidResize:(NSNotification*)notification { [self layoutControls]; }
- (void)layoutControls {
    if (!controls.count) return;
    NSSize s = window.contentView.bounds.size;
    const CGFloat extra = self.extraHeight;
    CGFloat w = floor(MIN(s.width-48, (s.height-196-extra)*8/3));
    CGFloat h = floor(w*3/8);
    screen.frame = NSMakeRect(floor((s.width-w)/2), 128+extra+floor((s.height-196-extra-h)/2), w, h);
    state.frame = NSMakeRect(212,s.height-43,s.width-240,24);
    primary.frame = NSMakeRect(s.width-187,10,166,40);
    const int order[] = {1,2,3,4,5,6,7, 11,9,10,12, 13,8,14};
    CGFloat unit = (s.width-74)/10.5, x = 22;
    for (int idNumber : order) {
        NSButton* button = controls[idNumber-1];
        if (idNumber == 11 || idNumber == 13) x += 15;
        CGFloat width = unit*(idNumber <= 7 ? 1 : .5);
        button.frame = NSMakeRect(round(x), 67+extra, round(width), 34);
        x += width;
    }
}

- (void)enable:(BOOL)enabled {
    interactive = enabled;
    for (NSButton* b in controls) b.enabled = enabled;
}

- (void)button:(NSButton*)sender { [self input:static_cast<Input>(sender.tag)]; }
- (void)action:(id)sender { [self doesNotRecognizeSelector:_cmd]; }
- (void)input:(Input)command { [self doesNotRecognizeSelector:_cmd]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)app { return YES; }
@end
