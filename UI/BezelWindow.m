//
//  BezelWindow.m
//  Flycut
//
//  Flycut by Gennadiy Potapov and contributors. Based on Jumpcut by Steve Cook.
//  Copyright 2011 General Arcade. All rights reserved.
//
//  This code is open-source software subject to the MIT License; see the homepage
//  at <https://github.com/TermiT/Flycut> for details.
//

#import "BezelWindow.h"
#import "Flycut-Swift.h"

@implementation BezelWindow

- (id)initWithContentRect:(NSRect)contentRect
				styleMask:(NSUInteger)aStyle
				  backing:(NSBackingStoreType)bufferingType
					defer:(BOOL)flag
			   showSource:(BOOL)showSource
{
	self = [super initWithContentRect:NSInsetRect(contentRect, -[FCBezelContent margin], -[FCBezelContent margin])
							styleMask:NSWindowStyleMaskNonactivatingPanel | NSWindowStyleMaskBorderless
							  backing:NSBackingStoreBuffered
								defer:NO];
	if ( self )
	{
		// On top of all other windows, with the Liquid Glass of the content as its only background.
		// The content draws the shadow, around the glass.
		[self setLevel:NSScreenSaverWindowLevel];
		[self setOpaque:NO];
		[self setBackgroundColor:[NSColor clearColor]];
		[self setHasShadow:NO];
		[self setMovableByWindowBackground:NO];

		content = [[FCBezelContent alloc] init];
		[content setShowsSource:showSource];
		[content setPosition:NSLocalizedString(@"Empty", @"The bezel without clippings")];
		[content setDarkness:[[NSUserDefaults standardUserDefaults] floatForKey:@"bezelAlpha"]];
		[self setContentView:[content view]];
	}
	return self;
}

- (void)dealloc
{
	[content release];
	[super dealloc];
}

- (BOOL)canBecomeKeyWindow
{
	return YES;
}

#pragma mark Content

- (NSString *)text
{
	return [content text];
}

- (void)setText:(NSString *)newText
{
	// The bezel gets slow when the text is huge, and it can't show that much of it anyway.
	if ([newText length] > 2000)
		newText = [newText substringToIndex:2000];
	[content setText:newText ? newText : @""];
}

- (void)setCharString:(NSString *)newChar
{
	[content setPosition:newChar ? newChar : @""];
}

- (void)setSource:(NSString *)newSource
{
	[content setSource:newSource ? newSource : @""];
}

- (void)setDate:(NSString *)newDate
{
	[content setDate:newDate ? newDate : @""];
}

- (void)setSourceIcon:(NSImage *)newSourceIcon
{
	[content setIcon:newSourceIcon];
}

- (void)setShowSource:(BOOL)showSource
{
	[content setShowsSource:showSource];
}

// Set while the favorites are shown.
- (void)setColor:(BOOL)value
{
	[content setIsFavorites:value];
}

- (void)setAlpha:(float)newValue
{
	[content setDarkness:newValue];
}

- (void)setBezelSize:(NSSize)size
{
	CGFloat margin = [FCBezelContent margin];
	NSRect frame = [self frame];
	[self setFrame:NSMakeRect(NSMinX(frame), NSMinY(frame), size.width + 2 * margin, size.height + 2 * margin)
		   display:NO];
}

// Whether an event is on the bezel itself, not in the room for its shadow around it.
- (BOOL)isOnBezel:(NSEvent *)theEvent
{
	CGFloat margin = [FCBezelContent margin];
	NSRect bezelRect = NSInsetRect([[self contentView] bounds], margin, margin);
	return NSPointInRect([[self contentView] convertPoint:[theEvent locationInWindow] fromView:nil], bezelRect);
}

#pragma mark Events

// The SwiftUI content handles no events itself, so the window takes them all before it does.
- (void)sendEvent:(NSEvent *)theEvent
{
	switch ( [theEvent type] ) {
		case NSEventTypeKeyDown:
			[delegate processBezelKeyDown:theEvent];
			return;
		case NSEventTypeFlagsChanged:
			if ( !( [theEvent modifierFlags] & ( NSEventModifierFlagCommand | NSEventModifierFlagOption
												| NSEventModifierFlagControl | NSEventModifierFlagShift ) ) )
				[delegate metaKeysReleased];
			return;
		case NSEventTypeScrollWheel:
		case NSEventTypeLeftMouseUp:
			if ( [self isOnBezel:theEvent] )
				[delegate processBezelMouseEvents:theEvent];
			return;
		default:
			[super sendEvent:theEvent];
	}
}

- (BOOL)performKeyEquivalent:(NSEvent*) theEvent
{
	if ( [self delegate] )
	{
		[delegate processBezelKeyDown:theEvent];
		return YES;
	}
	return NO;
}

- (id<BezelWindowDelegate>)delegate {
	return delegate;
}

- (void)setDelegate:(id<BezelWindowDelegate>)newDelegate {
	delegate = newDelegate;
	super.delegate = newDelegate;
}

@end
