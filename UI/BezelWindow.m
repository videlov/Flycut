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
	if ( !newText )
		newText = @"";
	NSString *search = [content search];
	if ( [search length] > 0 )
		newText = [self excerptOf:newText showing:search];
	// The bezel gets slow when the text is huge, and it can't show that much of it anyway.
	if ([newText length] > 2000)
		newText = [newText substringToIndex:2000];
	[content setText:newText];
}

// The text to show while searching: all of it when the first match shows anyway. Otherwise, so
// that the match shows near the top, from up to two short lines before the line with the match,
// or in a long line from a word about a line before it, after an ellipsis.
- (NSString *)excerptOf:(NSString *)text showing:(NSString *)search
{
	NSRange match = [text rangeOfString:search options:NSCaseInsensitiveSearch];
	if ( match.location == NSNotFound || match.location == 0 )
		return text;
	// The room for the text as BezelView lays it out: 14 pt with 2 pt between lines, in the bezel
	// without its padding (16), search field (32), header (30), footer (26), the spacing between
	// them (12) and the padding around the text (14 by 12).
	NSFont *font = [NSFont systemFontOfSize:14];
	NSSize size = [self bezelSize];
	CGFloat width = size.width - 2 * 16 - 2 * 14;
	CGFloat height = size.height - 2 * 16 - ( 32 + 12 ) - ( [content showsSource] ? 30 + 12 : 0 ) - ( 26 + 12 ) - 2 * 12;
	CGFloat lineHeight = ceil([font ascender] - [font descender] + [font leading]) + 2;
	if ( match.location < 5000 && width > 0 ) {
		NSMutableParagraphStyle *style = [[[NSMutableParagraphStyle alloc] init] autorelease];
		[style setLineSpacing:2];
		NSRect upToMatch = [[text substringToIndex:NSMaxRange(match)]
								boundingRectWithSize:NSMakeSize(width, CGFLOAT_MAX)
											 options:NSStringDrawingUsesLineFragmentOrigin
										  attributes:@{ NSFontAttributeName: font, NSParagraphStyleAttributeName: style }];
		// a line to spare, in case SwiftUI wraps a line differently
		if ( NSHeight(upToMatch) + lineHeight <= height )
			return text;
	}
	NSUInteger perLine = MAX(20, (NSUInteger)( width / 7 ));
	NSUInteger lineStart = [text lineRangeForRange:NSMakeRange(match.location, 0)].location;
	NSUInteger start = lineStart;
	if ( match.location - lineStart > 2 * perLine ) {
		NSUInteger from = match.location - perLine;
		NSRange space = [text rangeOfCharacterFromSet:[NSCharacterSet whitespaceCharacterSet]
											  options:0
												range:NSMakeRange(from, match.location - from)];
		start = space.location != NSNotFound ? NSMaxRange(space) : [text rangeOfComposedCharacterSequenceAtIndex:from].location;
	} else {
		for ( int i = 0; i < 2 && start > 0; i++ ) {
			NSRange previous = [text lineRangeForRange:NSMakeRange(start - 1, 0)];
			if ( previous.length > perLine )
				break;
			start = previous.location;
		}
		// not from an empty line
		while ( start < lineStart ) {
			NSRange line = [text lineRangeForRange:NSMakeRange(start, 0)];
			if ( [[[text substringWithRange:line] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] length] > 0 )
				break;
			start = NSMaxRange(line);
		}
	}
	if ( start == 0 )
		return text;
	return [@"\u2026" stringByAppendingString:[text substringFromIndex:start]];
}

// The size of the bezel itself, without the room for its shadow.
- (NSSize)bezelSize
{
	CGFloat margin = [FCBezelContent margin];
	return NSMakeSize(NSWidth([self frame]) - 2 * margin, NSHeight([self frame]) - 2 * margin);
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

- (void)setSearch:(NSString *)newSearch
{
	[content setSearch:newSearch];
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
