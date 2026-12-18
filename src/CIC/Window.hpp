#pragma once

#import <AppKit/AppKit.h>
#include "Client.hpp"

NSString* tr(NSString* de, NSString* en);
NSColor* color(int rgb);
NSTextField* label(CGFloat size, NSFontWeight weight, int rgb, NSString* title);
NSImage* imageOf(const cic::Frame& frame);

@interface Key : NSButton
@property BOOL accent;
@end

@interface Panel : NSView
@property (nonatomic, strong) NSImage* frameImage;
@property (copy) void (^frameAvailabilityChanged)(BOOL);
- (NSData*)displayPNG;
@property (copy) NSString* headline;
@property (copy) NSString* hint;
@property NSInteger ticks;
@end

// Both applications share the display, rotary dial and keyboard mapping.
@interface CICWindow : NSObject <NSApplicationDelegate, NSWindowDelegate, NSMenuItemValidation> {
    NSWindow* window;
    Panel* screen;
    NSTextField* state;
    NSButton* primary;
    NSMutableArray<NSButton*>* controls;
    BOOL interactive;
    double wheel;
}
- (void)buildWindow:(NSString*)title;
- (void)showWindow;
- (CGFloat)extraHeight;
- (void)layoutControls;
- (void)setDisplayOnly:(BOOL)enabled;
- (void)enable:(BOOL)enabled;
- (void)input:(cic::Input)command;
- (void)action:(id)sender;
@end
