#import "Window.hpp"
#include "Updates.hpp"

namespace cic::updates {

bool allowAppLaunch() {
    const auto notice = check();
    if (!notice) return true;

    if (@available(macOS 14.0, *)) [NSApp activate];
    else [NSApp activateIgnoringOtherApps:YES];

    NSString* version = [NSString stringWithUTF8String:notice->version.c_str()];
    NSAlert* alert = [NSAlert new];
    if (notice->required) {
        alert.messageText = tr(@"Update erforderlich", @"Update required");
        alert.informativeText = [NSString stringWithFormat:
            tr(@"Installiere Chavder CIC %@ von GitHub, bevor du die App erneut startest.",
               @"Install Chavder CIC %@ from GitHub before reopening the app."), version];
    } else {
        alert.messageText = tr(@"Update verfügbar", @"Update available");
        alert.informativeText = [NSString stringWithFormat:
            tr(@"Chavder CIC %@ ist auf GitHub verfügbar. Du kannst die aktuelle Version weiterverwenden.",
               @"Chavder CIC %@ is available on GitHub. You can keep using your current version."), version];
    }
    [alert addButtonWithTitle:tr(@"Release öffnen", @"Open release")];
    [alert addButtonWithTitle:notice->required ? tr(@"Beenden", @"Quit") : tr(@"Später", @"Later")];
    if ([alert runModal] == NSAlertFirstButtonReturn) {
        NSString* link = [NSString stringWithUTF8String:releaseUrl(*notice).c_str()];
        if (![NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:link]]) {
            NSAlert* failure = [NSAlert new];
            failure.messageText = tr(@"Öffne diesen Link im Browser", @"Open this link in your browser");
            failure.informativeText = link;
            [failure runModal];
        }
    }
    return !notice->required;
}

} // namespace cic::updates
