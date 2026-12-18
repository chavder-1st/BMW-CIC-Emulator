#import "Window.hpp"
#include "Service.hpp"
#include "Updates.hpp"
#include <atomic>
#include <memory>

using cic::Input;
using Generation = std::shared_ptr<std::atomic_bool>;

@interface Desktop : CICWindow {
    NSButton *secondary, *setup;
    LocalService* service;
    NSPopUpButton* environments;
    dispatch_queue_t frames, inputs;
    Generation live;
    NSString* current;
    NSInteger pending;
    BOOL testing;
}
@end

@implementation Desktop
- (void)applicationDidFinishLaunching:(NSNotification*)notification {
#ifndef CIC_REVIEW
    if (!cic::updates::allowAppLaunch()) { [NSApp terminate:nil]; return; }
#endif
    service = [LocalService new];
    frames = dispatch_queue_create("studio.chavder.cic.frames", DISPATCH_QUEUE_SERIAL);
    inputs = dispatch_queue_create("studio.chavder.cic.input", DISPATCH_QUEUE_SERIAL);
    [self buildWindow:@"Chavder CIC"];
    auto add = ^(NSView* view) { [window.contentView addSubview:view]; };
    secondary = [Key buttonWithTitle:@"" target:self action:@selector(other:)];
    secondary.font = [NSFont systemFontOfSize:14 weight:NSFontWeightMedium];
    add(secondary);
    setup = [Key buttonWithTitle:tr(@"IDEmu öffnen", @"Open IDEmu") target:self action:@selector(openSetup:)];
    setup.font = secondary.font;
    add(setup);
    environments = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    add(environments);
    [self layoutControls];
    [self reset:NO];
#ifdef CIC_REVIEW
    [self review];
    [NSApp terminate:nil];
#else
    [self showWindow];
#endif
}

- (void)layoutControls {
    [super layoutControls];
    NSSize s = window.contentView.bounds.size;
    secondary.frame = NSMakeRect(s.width-354,10,162,40);
    setup.frame = NSMakeRect(s.width-521,10,162,40);
    environments.frame = NSMakeRect(s.width-480,s.height-48,220,34);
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
