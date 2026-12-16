//
//  BezelWindow.h
//  Flycut
//
//  Flycut by Gennadiy Potapov and contributors. Based on Jumpcut by Steve Cook.
//  Copyright 2011 General Arcade. All rights reserved.
//
//  This code is open-source software subject to the MIT License; see the homepage
//  at <https://github.com/TermiT/Flycut> for details.
//


#import <Cocoa/Cocoa.h>

@protocol BezelWindowDelegate <NSWindowDelegate>

-(void)processBezelKeyDown:(NSEvent *)theEvent;
-(void)processBezelMouseEvents:(NSEvent *)theEvent;
-(void)metaKeysReleased;

@end

@class FCBezelContent;

// The panel that the Flycut shortcut opens. Its content is SwiftUI (BezelView.swift); the panel
// passes keys, the scroll wheel and clicks to its delegate.
@interface BezelWindow : NSPanel {
	FCBezelContent			*content;
	id<BezelWindowDelegate>	delegate;
}

// contentRect is the bezel itself; the window is larger by the room for its shadow.
- (id)initWithContentRect:(NSRect)contentRect
				styleMask:(NSUInteger)aStyle
				  backing:(NSBackingStoreType)bufferingType
					defer:(BOOL)flag
			   showSource:(BOOL)showSource;

- (NSString *)text;
- (void)setText:(NSString *)newText;
- (void)setCharString:(NSString *)newChar;
- (void)setAlpha:(float)newValue;
- (void)setSource:(NSString *)newSource;
- (void)setDate:(NSString *)newDate;
- (void)setSourceIcon:(NSImage *)newSourceIcon;
- (void)setShowSource:(BOOL)showSource;
// The search field's text, nil for no search field. Set it before the text, which then starts
// where the search is found if that is further in than its first lines.
- (void)setSearch:(NSString *)newSearch;
// The size of the bezel itself; the window is larger by the room for its shadow.
- (void)setBezelSize:(NSSize)size;

- (id<BezelWindowDelegate>)delegate;
- (void)setDelegate:(id<BezelWindowDelegate>)newDelegate;

@end
