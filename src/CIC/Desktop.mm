#import <AppKit/AppKit.h>
#include "Service.hpp"
#include <atomic>
#include <memory>

using cic::Input;
using Generation = std::shared_ptr<std::atomic_bool>;

static NSString* tr(NSString* de, NSString* en) {
    return [NSLocale.preferredLanguages.firstObject hasPrefix:@"de"] ? de : en;
}

static NSColor* color(int rgb) {
    return [NSColor colorWithSRGBRed:((rgb >> 16) & 255) / 255.0 green:((rgb >> 8) & 255) / 255.0
                                blue:(rgb & 255) / 255.0 alpha:1];
}

static NSTextField* label(CGFloat size, NSFontWeight weight, int rgb, NSString* title) {
    NSTextField* field = [NSTextField labelWithString:title];
    field.font = [NSFont systemFontOfSize:size weight:weight];
    field.textColor = color(rgb);
    field.lineBreakMode = NSLineBreakByTruncatingTail;
    return field;
}

static NSImage* imageOf(const cic::Frame& frame) {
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

@interface Key : NSButton
@property BOOL accent;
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
@interface Panel : NSView
@property NSImage* frameImage;
@property (copy) NSString* headline;
@property (copy) NSString* hint;
@property NSInteger ticks;
@end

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
    write(@"SH7785     /     QNX 6.3.2     /     1280 × 480", NSMakeRect(77,398,715,32), 17, NSFontWeightMedium, 0x91a9be, false);
}
@end

@interface Desktop : NSObject <NSApplicationDelegate, NSWindowDelegate> {
    NSWindow* window;
    Panel* screen;
    NSTextField* state;
    NSButton *primary, *secondary, *setup;
    LocalService* service;
    NSPopUpButton* environments;
    NSMutableArray<NSButton*>* controls;
    dispatch_queue_t frames, inputs;
    Generation live;
    NSString* current;
    NSInteger pending;
    BOOL testing, interactive;
    double wheel;
}
@end

@implementation Desktop
- (void)applicationDidFinishLaunching:(NSNotification*)notification {
    service = [LocalService new];
    frames = dispatch_queue_create("studio.chavder.cic.frames", DISPATCH_QUEUE_SERIAL);
    inputs = dispatch_queue_create("studio.chavder.cic.input", DISPATCH_QUEUE_SERIAL);
    [NSApp setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua]];
    NSMenu* menu = [NSMenu new];
    NSMenuItem* app = [menu addItemWithTitle:@"" action:nil keyEquivalent:@""];
    app.submenu = [NSMenu new];
    [app.submenu addItemWithTitle:tr(@"Beenden", @"Quit") action:@selector(terminate:) keyEquivalent:@"q"];
    NSApp.mainMenu = menu;
    window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,1064,592)
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable |
            NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
    window.delegate = self;
    window.title = @"Chavder CIC";
    window.releasedWhenClosed = NO;
    window.contentMinSize = NSMakeSize(920, 538);
    window.backgroundColor = color(0x101217);
    window.contentView = [[Background alloc] initWithFrame:window.contentView.bounds];
    auto add = ^(NSView* view) { [window.contentView addSubview:view]; };
    NSTextField* brand = label(18,NSFontWeightSemibold,0xf6f7fa,@"Chavder CIC");
    brand.frame = NSMakeRect(26,546,170,26);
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
    secondary = [Key buttonWithTitle:@"" target:self action:@selector(other:)];
    secondary.font = [NSFont systemFontOfSize:14 weight:NSFontWeightMedium];
    add(secondary);
    setup = [Key buttonWithTitle:tr(@"IDEmu öffnen", @"Open IDEmu") target:self action:@selector(openSetup:)];
    setup.font = secondary.font;
    add(setup);
    environments = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    add(environments);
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
    [self reset:NO];
    [window center];
#ifdef CIC_REVIEW
    [self review];
    [NSApp terminate:nil];
    return;
#endif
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
    CGFloat w = floor(MIN(s.width-48, (s.height-196)*8/3));
    CGFloat h = floor(w*3/8);
    screen.frame = NSMakeRect(floor((s.width-w)/2), 128+floor((s.height-196-h)/2), w, h);
    state.frame = NSMakeRect(212,s.height-43,s.width-240,24);
    primary.frame = NSMakeRect(s.width-187,10,166,40);
    secondary.frame = NSMakeRect(s.width-354,10,162,40);
    setup.frame = NSMakeRect(s.width-521,10,162,40);
    environments.frame = NSMakeRect(s.width-480,s.height-48,220,34);
    const int order[] = {1,2,3,4,5,6,7, 11,9,10,12, 13,8,14};
    CGFloat unit = (s.width-74)/10.5, x = 22;
    for (int idNumber : order) {
        NSButton* button = controls[idNumber-1];
        if (idNumber == 11 || idNumber == 13) x += 15;
        CGFloat width = unit*(idNumber <= 7 ? 1 : .5);
        button.frame = NSMakeRect(round(x), 67, round(width), 34);
        x += width;
    }
}

- (void)enable:(BOOL)enabled {
    interactive = enabled;
    for (NSButton* b in controls) b.enabled = enabled;
}

- (void)reset:(BOOL)failed {
    if (live) *live = false;
    live.reset();
    current = nil;
    pending = 0;
    testing = NO;
    wheel = 0;
    [self enable:NO];
    screen.frameImage = nil;
    screen.ticks = 0;
    screen.headline = failed ? tr(@"Verbindung unterbrochen", @"Connection interrupted") :
        tr(@"CIC verbinden", @"Connect to CIC");
    if (failed) {
        screen.hint = tr(@"Prüfe, ob die CIC-Umgebung in IDEmu noch läuft. Verbinde dich anschließend erneut.",
                         @"Check that your CIC environment is still running in IDEmu, then reconnect.");
    } else if (service.installed) {
        screen.hint = tr(@"„Verbinden“ startet bei Bedarf den lokalen IDEmu-Dienst und prüft, ob dein CIC startbereit ist.\nDer Tastentest funktioniert auch ohne BMW-Software.",
                         @"Connect starts the local IDEmu service if needed and checks whether CIC is ready.\nYou can test the controls without BMW software.");
    } else {
        screen.hint = tr(@"Starte IDEmu auf diesem Mac und wähle „Verbinden“.\nDer Tastentest funktioniert auch ohne BMW-Software.",
                         @"Start IDEmu on this Mac, then choose Connect.\nYou can test the controls without BMW software.");
    }
    [screen setNeedsDisplay:YES];
    state.textColor = color(failed ? 0xffaa70 : 0xb7c7d7);
    state.stringValue = failed ? tr(@"Verbindung verloren", @"Connection lost") : @"IDEmu    /    127.0.0.1:8765";
    setup.hidden = YES;
    primary.toolTip = nil;
    primary.enabled = YES;
    primary.title = failed ? tr(@"Erneut verbinden", @"Reconnect") : tr(@"Verbinden", @"Connect");
    secondary.hidden = NO;
    secondary.title = tr(@"Tastentest", @"Test controls");
    [environments removeAllItems];
    environments.hidden = YES;
}

- (void)other:(id)sender {
    if (testing || !environments.hidden) { [self reset:NO]; return; }
    [self reset:NO];
    testing = YES;
    [self enable:YES];
    state.stringValue = tr(@"Lokaler Tastentest", @"Local controller test");
    secondary.title = tr(@"Test beenden", @"End test");
    screen.headline = tr(@"Controller testen", @"Test the controller");
    screen.hint = tr(@"Drehe mit ↑ und ↓ am Controller oder drücke eine Taste. Die Markierung am Ring zeigt die Position.\nEs werden keine Eingaben an IDEmu gesendet.",
                     @"Use ↑ and ↓ to rotate the dial or press a button. The marker on the ring shows its position.\nNo controls are sent to IDEmu.");
    [screen setNeedsDisplay:YES];
}

- (void)openSetup:(id)sender {
    [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"http://127.0.0.1:8765/"]];
}

- (void)connectionError:(NSString*)hint {
    [self reset:YES];
    screen.headline = tr(@"IDEmu nicht erreichbar", @"IDEmu unavailable");
    screen.hint = hint;
    state.stringValue = tr(@"Verbindung fehlgeschlagen", @"Connection failed");
    [screen setNeedsDisplay:YES];
}

- (void)action:(id)sender {
    if (live) { [self reset:NO]; return; }
    NSString* selected = environments.hidden ? nil : environments.titleOfSelectedItem;
    [self reset:NO];
    primary.enabled = NO;
    secondary.hidden = YES;
    state.stringValue = tr(@"Prüfe IDEmu …", @"Checking IDEmu …");
    primary.title = tr(@"Verbinde …", @"Connecting …");
    screen.headline = selected ? tr(@"CIC startet …", @"Starting CIC …") : tr(@"IDEmu wird geprüft …", @"Checking IDEmu …");
    screen.hint = tr(@"Lokale Verbindung auf diesem Mac", @"Local connection on this Mac");
    [screen setNeedsDisplay:YES];
    dispatch_async(frames, ^{
        @autoreleasepool {
            try {
                cic::Client client;
                if (selected) client.start(selected.UTF8String);
                auto list = selected ? client.catalog() : [self->service connect:client];
                if (!list.running.empty() && list.available(list.running)) client.status(list.running);
                std::optional<cic::Packages> packages;
                if (list.running.empty() && list.ready.empty()) {
                    try { packages = client.packages(); }
                    catch (const std::runtime_error&) { /* Older servers may lack this endpoint. */ }
                }
                dispatch_async(dispatch_get_main_queue(), ^{
                    [self found:list packages:packages];
                });
            } catch (cic::LaunchProblem problem) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    NSString* hint;
                    switch (problem) {
                        case cic::LaunchProblem::missing:
                            hint = tr(@"Der lokale Dienst läuft nicht. Starte IDEmu auf Port 8765 und klicke auf „Erneut verbinden“.",
                                      @"No service is listening. Start IDEmu on port 8765, then choose Reconnect."); break;
                        case cic::LaunchProblem::failed:
                            hint = tr(@"IDEmu konnte nicht starten. Prüfe Python 3 und die lokale IDEmu-Installation.",
                                      @"IDEmu could not start. Check Python 3 and the local IDEmu installation."); break;
                        case cic::LaunchProblem::timeout:
                            hint = tr(@"Der Dienst antwortet noch nicht auf Port 8765. Versuche es gleich erneut.",
                                      @"The service has not answered on port 8765 yet. Try again shortly."); break;
                    }
                    [self connectionError:hint];
                });
            } catch (...) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (selected) {
                        [self reset:YES];
                        screen.headline = tr(@"CIC-Start fehlgeschlagen", @"CIC failed to start");
                        screen.hint = tr(@"Prüfe die ausgewählte Umgebung in IDEmu und verbinde dich erneut.",
                                         @"Check the selected environment in IDEmu and reconnect.");
                        setup.hidden = NO;
                    } else {
                        [self connectionError:tr(@"Keine gültige IDEmu-Antwort auf Port 8765. Prüfe, ob dort ein anderer Dienst läuft.",
                                                 @"No valid IDEmu reply on port 8765. Check for another service on this port.")];
                    }
                });
            }
        }
    });
}

- (void)found:(const cic::Catalog&)list packages:(const std::optional<cic::Packages>&)packages {
    [self reset:NO];
    state.textColor = color(0x75dfb1);
    if (!list.running.empty() && list.available(list.running)) {
        current = [NSString stringWithUTF8String:list.running.c_str()];
        live = std::make_shared<std::atomic_bool>(true);
        primary.title = tr(@"Trennen", @"Disconnect");
        primary.toolTip = tr(@"Die Umgebung läuft in IDEmu weiter.", @"The guest keeps running in IDEmu.");
        secondary.hidden = YES;
        screen.headline = tr(@"Warte auf Bild …", @"Waiting for video …");
        screen.hint = tr(@"Die Verbindung zu IDEmu steht.", @"Connected to IDEmu.");
        state.stringValue = current;
        [self poll:-1];
    } else if (!list.running.empty() || list.ready.empty()) {
        setup.hidden = NO;
        primary.title = tr(@"Erneut prüfen", @"Check again");
        state.stringValue = tr(@"IDEmu verbunden   ·   Lokal", @"IDEmu connected   ·   Local");
        if (!list.running.empty()) {
            screen.headline = tr(@"Andere Umgebung aktiv", @"Another guest is active");
            screen.hint = tr(@"Beende die andere Umgebung in IDEmu. Wähle danach „Erneut prüfen“.",
                             @"Stop the other environment in IDEmu, then choose Check again.");
        } else if (packages && !packages->missing.empty()) {
            screen.headline = tr(@"BMW-Software fehlt", @"BMW software missing");
            NSMutableArray* ids = [NSMutableArray new];
            for (const auto& key : packages->missing) [ids addObject:[NSString stringWithUTF8String:key.c_str()]];
            NSString* version = [NSString stringWithUTF8String:packages->version.c_str()];
            screen.hint = [NSString stringWithFormat:
                tr(@"Für das CIC-Menü fehlt noch die Firmware. Öffne IDEmu und wähle deine CIC-High-Pakete aus.\nSWFL  %@    ·    Version  %@",
                   @"To start the CIC menu, open IDEmu and select your CIC High firmware packages.\nSWFL  %@    ·    Version  %@"),
                [ids componentsJoinedByString:@" + "], version];
        } else {
            screen.headline = tr(@"CIC einrichten", @"Set up CIC");
            screen.hint = tr(@"Erstelle oder vervollständige eine CIC-High-Umgebung in IDEmu. Wähle danach „Erneut prüfen“.",
                             @"Create or finish building a CIC High environment in IDEmu. Then choose Check again.");
        }
    } else {
        for (auto& name : list.ready) [environments addItemWithTitle:[NSString stringWithUTF8String:name.c_str()]];
        environments.hidden = NO;
        primary.title = tr(@"CIC starten", @"Start CIC");
        secondary.title = tr(@"Abbrechen", @"Cancel");
        state.stringValue = tr(@"Startbereit in IDEmu", @"Ready in IDEmu");
        screen.headline = tr(@"CIC auswählen", @"Select a CIC");
        screen.hint = tr(@"Wähle die Umgebung oben im Fenster. „CIC starten“ startet die ausgewählte Umgebung in IDEmu. Nach dem Trennen läuft sie weiter.",
                         @"Select an environment at the top. Start CIC boots it in IDEmu. Disconnecting leaves it running.");
    }
    [screen setNeedsDisplay:YES];
}

- (void)poll:(int64_t)since {
    const auto token = live;
    NSString* name = current;
    dispatch_async(frames, ^{
        @autoreleasepool {
            if (!*token) return;
            try {
                cic::Client client;
                auto update = client.frame(since);
                // The runtime can change while a long-poll is pending.
                auto status = client.status(name.UTF8String);
                if (!*token) return;
                NSImage* image = update ? imageOf(*update) : nil;
                const auto sequence = update ? update->sequence : since;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 16*NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
                    if (!*token) return;
                    if (image) { self->screen.frameImage = image; [self->screen setNeedsDisplay:YES]; }
                    [self enable:!status.booting && self->screen.frameImage != nil];
                    NSString* info = status.booting ? [NSString stringWithFormat:@"%d %%", status.progress] : @"1280 × 480";
                    self->state.stringValue = [NSString stringWithFormat:@"CIC   /   %@   /   %@",name, info];
                    [self poll:sequence];
                });
            } catch (...) {
                dispatch_async(dispatch_get_main_queue(), ^{ if (*token) [self reset:YES]; });
            }
        }
    });
}

- (void)button:(NSButton*)sender { [self input:static_cast<Input>(sender.tag)]; }
- (void)input:(Input)command {
    if (!interactive) return;
    if (testing) {
        if (command == Input::next) ++screen.ticks;
        if (command == Input::previous) --screen.ticks;
        screen.headline = controls[static_cast<int>(command)-1].title;
        screen.hint = [NSString stringWithFormat:tr(@"Drehposition    %ld\nLokaler Test ohne Verbindung zum Fahrzeug oder Emulator.",
                                                  @"Dial position    %ld\nLocal test without a vehicle or emulator connection."), (long)screen.ticks];
        [screen setNeedsDisplay:YES];
        return;
    }
    if (!live || pending >= 12) return;
    ++pending;
    const auto token = live;
    NSString* name = current;
    dispatch_async(inputs, ^{
        @autoreleasepool {
            if (!*token) return;
            try {
                cic::Client().send(name.UTF8String, command);
                dispatch_async(dispatch_get_main_queue(), ^{ if (*token) --self->pending; });
            } catch (...) {
                *token = false;
                dispatch_async(dispatch_get_main_queue(), ^{ if (self->live == token) [self reset:YES]; });
            }
        }
    });
}
#ifdef CIC_REVIEW
#include "../../tests/CIC/Review.inc"
#endif
- (void)applicationWillTerminate:(NSNotification*)notification {
    if (live) *live = false;
    [service shutdown];
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)app { return YES; }
@end

int main(int argc, char** argv) {
    @autoreleasepool {
        if (argc == 2 && std::string(argv[1]) == "--check") {
            try {
                const auto list = cic::Client().catalog();
                printf("Ready CIC environments: %zu\n", list.ready.size());
                if (list.available(list.running)) {
                    auto status = cic::Client().status(list.running);
                    puts(status.booting ? "CIC booting" : "CIC running");
                }
                return 0;
            } catch (...) {
                fputs("Cannot validate local IDEmu on 127.0.0.1:8765.\n",stderr);
                return 1;
            }
        }
        NSApplication* app = NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyRegular];
        __attribute__((objc_precise_lifetime)) Desktop* desktop = [Desktop new];
        app.delegate = desktop;
        [app run];
    }
    return 0;
}
