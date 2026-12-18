#import "Bench.hpp"
#include "LabServices.hpp"
#include <IOKit/IOKitLib.h>
#include <cstdio>

using namespace cic::lab;

[[maybe_unused]] static bool hasPhone() {
    // Look only at the class name of attached USB products, never at device IDs.
    io_iterator_t iter = IO_OBJECT_NULL;
    if (IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOUSBHostDevice"), &iter) != KERN_SUCCESS)
        return false;
    bool found = false;
    while (auto device = IOIteratorNext(iter)) {
        auto value = IORegistryEntryCreateCFProperty(device, CFSTR("USB Product Name"), kCFAllocatorDefault, 0);
        if (value) {
            if (CFGetTypeID(value) == CFStringGetTypeID() && [(__bridge NSString*)value containsString:@"iPhone"])
                found = true;
            CFRelease(value);
        }
        IOObjectRelease(device);
    }
    IOObjectRelease(iter);
    return found;
}

static void textAt(NSString* text, NSRect area, CGFloat size, NSFontWeight weight, int ink) {
    NSMutableParagraphStyle* style = [NSMutableParagraphStyle new];
    style.lineSpacing = 3;
    [text drawInRect:area withAttributes:@{NSFontAttributeName:[NSFont systemFontOfSize:size weight:weight],
        NSForegroundColorAttributeName:color(ink),NSParagraphStyleAttributeName:style}];
}

@implementation Bench {
    NSArray<NSButton*>* tabs;
    Key *first, *second, *ignition;
    int power;
    NSInteger selected;
    Services demo;
    int progress, speed, gps, connected, polled, replies, fix, voltage;
    BOOL readings, phonePresent, hub;
}

- (BOOL)isFlipped { return YES; }
- (instancetype)initWithFrame:(NSRect)frame {
    if ((self = [super initWithFrame:frame])) {
        NSMutableArray* buttons = [NSMutableArray new];
        for (NSString* name in @[@"Navigation",tr(@"Fahrzeug",@"Vehicle"),tr(@"Telefon",@"Phone"),@"ConnectedDrive",@"CarPlay"]) {
            NSButton* key = [NSButton buttonWithTitle:name target:self action:@selector(tab:)];
            key.tag = buttons.count;
            key.bordered = NO;
            key.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
            [self addSubview:key];
            [buttons addObject:key];
        }
        tabs = buttons;
        first = [Key buttonWithTitle:@"" target:self action:@selector(clickButton:)];
        second = [Key buttonWithTitle:@"" target:self action:@selector(clickButton:)];
        second.tag = 1;
        ignition = [Key buttonWithTitle:@"" target:self action:@selector(clickButton:)];
        ignition.tag = 2;
        for (Key* key in @[first,second,ignition]) {
            key.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
            [self addSubview:key];
        }
        [self reset];
    }
    return self;
}

- (void)layout {
    [super layout];
    CGFloat w = NSWidth(self.bounds);
    for (NSButton* tab in tabs) tab.frame = NSMakeRect(10+tab.tag*(w-178)/5,4,(w-178)/5,36);
    first.frame = NSMakeRect(w-205,64,185,36);
    second.frame = NSMakeRect(w-205,106,185,36);
    if (selected == 1) {
        first.frame = NSMakeRect(w-205,64,92,36);
        second.frame = NSMakeRect(w-112,64,92,36);
    }
    ignition.frame = NSMakeRect(w-205,106,185,36);
}

- (void)reset {
    demo = Services{};
    _ready = readings = NO;
    progress = speed = gps = connected = polled = replies = voltage = 0;
    fix = -1;
    power = 0;
    [self selectPage:0];
}

- (void)setReady:(BOOL)ready {
    if (_ready == ready) return;
    _ready = ready;
    if (ready && demo.service() == Service::received && self.sendCommand) self.sendCommand(26);
    [self update];
}

- (void)tick {
    const auto previous = demo.service();
    demo.tick();
    if (_ready && previous == Service::pending && demo.service() == Service::received && self.sendCommand)
        self.sendCommand(26);
    if (selected == 2 || selected == 3) [self update];
}

- (void)report:(const std::string&)line {
    if (line == "v124" || line == "v138") {
        voltage = line == "v124" ? 124 : 138;
        [self update];
        return;
    }
    if (line == "+power" || line == "-power") {
        power = line == "+power" ? 1 : -1;
        [self update];
        return;
    }
    int a,b,c,d,e,f,g,h;
    if (sscanf(line.c_str(),"@%4d,%3d,%1d,%1d,%1d,%9d,%2d,%3d",&a,&b,&c,&d,&e,&f,&g,&h) != 8 ||
        a < 0 || a > 1000 || b < 0 || c > 1 || d > 1 || e > 1 || f < 0 || g < -1 || g > 5 ||
        (h && h != 124 && h != 138)) return;
    progress = a; speed = b; gps = c; connected = d; polled = e; replies = f; fix = g; voltage = h;
    readings = YES;
    if (selected < 2) [self update];
}

- (void)selectPage:(NSInteger)page {
    if (page < 0 || page >= (NSInteger)tabs.count) return;
    selected = page;
    self.needsLayout = YES;
    if (selected == 4) {
#ifdef CIC_REVIEW
        phonePresent = hub = NO;
#else
        phonePresent = hasPhone();
        hub = [NSFileManager.defaultManager fileExistsAtPath:@"/Applications/Xcode.app/Contents/Applications/DeviceHub.app"];
#endif
    }
    for (NSButton* button in tabs)
        button.contentTintColor = color(button.tag == selected ? 0x7de2cc : 0xb9c6d6);
    [self update];
}

- (void)tab:(NSButton*)sender { [self selectPage:sender.tag]; }
- (void)clickButton:(NSButton*)sender { [self performAction:sender.tag]; }

- (void)performAction:(NSInteger)action {
    if (selected == 1 && action == 2) {
        if (_ready && power != 1 && self.sendCommand) self.sendCommand(28);
    } else if (selected < 2 && _ready && (readings || selected == 1) && self.sendCommand) {
        if (selected == 0) {
            self.sendCommand(action ? (gps ? 24 : 25) : (speed ? 22 : 23));
        } else self.sendCommand(action ? 20 : 21);
    } else if (selected == 2) {
        if (action) {
            if (demo.phone() == Phone::ringing) demo.hangUp();
            else demo.unpair();
        } else {
            switch (demo.phone()) {
                case Phone::idle: demo.pair(); break;
                case Phone::paired: demo.incoming(); break;
                case Phone::ringing: demo.accept(); break;
                case Phone::active: demo.hangUp(); break;
            }
        }
    } else if (selected == 3) {
        if (demo.service() == Service::idle) demo.requestService();
        else {
            if (_ready && demo.service() == Service::received && self.sendCommand) self.sendCommand(27);
            demo.clearService();
        }
    } else if (selected == 4) [self selectPage:4];
    [self update];
}

- (void)update {
    first.enabled = second.enabled = selected >= 2 || (_ready && (readings || selected == 1));
    second.hidden = selected > 2;
    ignition.hidden = selected != 1;
    ignition.enabled = _ready && power != 1;
    ignition.title = power == 1 ? tr(@"Zündung gesendet",@"Power sent") : tr(@"Zündung simulieren",@"Simulate ignition");
    switch (selected) {
        case 0:
            first.title = speed ? tr(@"Route pausieren",@"Pause route") : tr(@"Route starten",@"Start route");
            second.title = gps ? tr(@"GPS aus",@"GPS off") : tr(@"GPS ein",@"GPS on");
            break;
        case 1:
            first.title = @"13,8 V";
            second.title = @"12,4 V";
            break;
        case 2:
            first.title = @[tr(@"Demo koppeln",@"Pair demo"),tr(@"Anruf simulieren",@"Simulate call"),
                            tr(@"Annehmen",@"Answer"),tr(@"Auflegen",@"Hang up")][(int)demo.phone()];
            second.title = demo.phone() == Phone::ringing ? tr(@"Ablehnen",@"Decline") : tr(@"Trennen",@"Disconnect");
            second.hidden = demo.phone() == Phone::idle;
            break;
        case 3:
            first.title = demo.service() == Service::idle ? tr(@"Service testen",@"Test service") : tr(@"Zurücksetzen",@"Reset");
            break;
        case 4:
            first.title = tr(@"Erneut prüfen",@"Check again");
            break;
    }
    [self setNeedsDisplay:YES];
}

- (void)route {
    // Schematic of the same four synthetic segments as the receiver.
    NSRect rect = NSMakeRect(44,76,108,66);
    [color(0x3e5967) setStroke];
    NSBezierPath* p = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:5 yRadius:5];
    p.lineWidth = 5; [p stroke];
    CGFloat t = progress/1000.0, x = 0, y = 1;
    constexpr CGFloat a = .286;
    if (t <= a) x = t/a;
    else if (t < .5) { x = 1; y = (.5-t)/(.5-a); }
    else if (t < .5+a) { x = 1-(t-.5)/a; y = 0; }
    else y = (t-.5-a)/(.5-a);
    [color(gps ? 0x7de2cc : 0xffaa70) setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(36+108*x,68+66*y,16,16)] fill];
    textAt([NSString stringWithFormat:@"%d %%",progress/10],NSMakeRect(75,99,65,21),15,NSFontWeightSemibold,0xc0d4dd);
}

- (void)drawRect:(NSRect)dirty {
    const CGFloat w = NSWidth(self.bounds);
    [color(0x192129) setFill];
    [[NSBezierPath bezierPathWithRoundedRect:self.bounds xRadius:13 yRadius:13] fill];
    [color(0x33404a) setFill];
    NSRectFill(NSMakeRect(0,43,w,1));
    [color(0x78dbc8) setFill];
    NSRectFill(NSMakeRect(16+selected*(w-178)/5,42,(w-178)/5-12,2));
    textAt(selected == 4 ? tr(@"MAC  /  PRÜFUNG",@"MAC  /  CHECK") : @"LAB  /  SIMULATION",
        NSMakeRect(w-148,15,144,20),11,NSFontWeightBold,0x7de2cc);
    NSString *main = @"", *detail = @"", *metric = @"", *caption = @"";
    switch (selected) {
        case 0:
            [self route];
            main = !readings ? (_ready ? tr(@"GPS-Modul fehlt",@"GPS module unavailable") : tr(@"GPS wird vorbereitet",@"Preparing GPS")) :
                [NSString stringWithFormat:tr(@"Teststrecke    ·    %d km/h",@"Test route    ·    %d km/h"),speed];
            detail = [NSString stringWithFormat:tr(@"GPS-Quelle %@    ·    Letzte CIC-Meldung %@\nSchematischer Rundkurs ohne Kartendaten.",
                                                   @"GPS source %@    ·    Last CIC report %@\nSchematic loop without map data."),
                      gps ? tr(@"aktiv",@"on") : tr(@"aus",@"off"),
                      fix == 3 ? @"3D" : fix < 0 ? @"—" : [@(fix) stringValue]];
            break;
        case 1:
            metric = voltage ? [NSString stringWithFormat:@"%.1f V",voltage/10.] : @"—";
            if ([NSLocale.preferredLanguages.firstObject hasPrefix:@"de"]) metric = [metric stringByReplacingOccurrencesOfString:@"." withString:@","];
            caption = tr(@"SOLLWERT",@"SET POINT");
            main = voltage ? tr(@"An den Emulator gesendet",@"Sent to the emulator") : tr(@"Batteriespannung wählen",@"Choose a battery voltage");
            detail = [NSString stringWithFormat:tr(@"Virtueller GPS-Empfänger %@    ·    %d Pakete vom CIC\nDie Spannung ist eine Vorgabe, kein Messwert.",
                                                   @"Virtual receiver %@    ·    %d packets from CIC\nVoltage is a simulated set point."),
                      !connected ? @"—" : polled ? tr(@"erkannt",@"detected") : tr(@"verbunden",@"connected"),replies];
            if (power == 1) detail = tr(@"Virtuelle Zündung angefordert. Das Display kann kurz ausgehen.\nDie Spannung ist ein simulierter Sollwert.",
                                       @"Virtual ignition requested. The display can briefly go blank.\nVoltage is a simulated set point.");
            if (power < 0) detail = tr(@"Das CIC hat keinen passenden Zündungsstatus angefordert.",
                                       @"The guest did not request a compatible power state.");
            break;
        case 2:
            metric = demo.phone() == Phone::active ? [NSString stringWithFormat:@"%02d:%02d",demo.callSeconds()/60,demo.callSeconds()%60] : @"TEL";
            caption = tr(@"TESTGERÄT",@"TEST DEVICE");
            main = @[tr(@"Kein Testgerät gekoppelt",@"No demo phone paired"),tr(@"Testtelefon verbunden",@"Demo phone paired"),
                     tr(@"Testanruf von Alex",@"Incoming test call from Alex"),tr(@"Gespräch mit Alex",@"In a test call with Alex")][(int)demo.phone()];
            detail = tr(@"Lokaler Anruftest ohne Bluetooth und Audio.\nDie Telefonfunktion im CIC bleibt getrennt.",
                        @"Local call test without Bluetooth or audio.\nThe CIC phone function remains separate.");
            break;
        case 3:
            metric = @[@"01",@"02",@"03"][(int)demo.service()];
            caption = tr(@"SERVICE-TEST",@"SERVICE TEST");
            main = @[tr(@"Serviceanfrage testen",@"Test a service request"),tr(@"Anfrage wird simuliert …",@"Simulating request …"),
                     tr(@"Testantwort erhalten",@"Test reply received")][(int)demo.service()];
            detail = demo.service() == Service::received ?
                tr(@"Demo-Werkstatt bestätigt die Anfrage.\nDie Antwort kommt lokal vom Mac.",@"The demo workshop confirmed the request.\nThis Mac generated the reply.") :
                tr(@"Simulation einer Terminanfrage.\nEs gibt keine Verbindung zu BMW.",@"Simulate an appointment request.\nNo connection to BMW.");
            break;
        case 4:
            metric = @"USB";
            caption = tr(@"GERÄTETEST",@"DEVICE CHECK");
            main = phonePresent ? tr(@"USB-iPhone erkannt",@"USB iPhone detected") : tr(@"Kein USB-iPhone erkannt",@"No USB iPhone detected");
            detail = [NSString stringWithFormat:tr(@"Apple Device Hub %@\nDas CIC-Labor hat keinen CarPlay-Empfänger.",
                                                   @"Apple Device Hub %@\nCIC Lab has no CarPlay receiver."),
                      hub ? tr(@"ist installiert.",@"is installed.") : tr(@"wurde nicht gefunden.",@"was not found.")];
            break;
    }
    if (selected != 0) {
        textAt(metric,NSMakeRect(32,77,160,40),30,NSFontWeightSemibold,0x87e3ce);
        textAt(caption,NSMakeRect(33,119,150,22),11,NSFontWeightSemibold,0x9cadbd);
    }
    textAt(main,NSMakeRect(195,65,w-410,31),21,NSFontWeightSemibold,0xf2f5fa);
    textAt(detail,NSMakeRect(196,101,w-412,63),14,NSFontWeightRegular,0xb7c7d7);
}
@end
