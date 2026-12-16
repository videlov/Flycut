//
//  AppController.m
//  Flycut
//
//  Flycut by Gennadiy Potapov and contributors. Based on Jumpcut by Steve Cook.
//  Copyright 2011 General Arcade. All rights reserved.
//
//  This code is open-source software subject to the MIT License; see the homepage
//  at <https://github.com/TermiT/Flycut> for details.
//

// AppController owns and interacts with the FlycutOperator, providing a user
// interface and platform-specific mechanisms.

#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>
#import "BezelWindow.h"
#import "FlycutOperator.h"
#import "SGHotKey.h"

@class SGHotKey;
@class FCSettingsWindowController;

@interface AppController : NSObject <NSMenuDelegate, NSApplicationDelegate, FlycutStoreDelegate, FlycutOperatorDelegate, BezelWindowDelegate> {
    BezelWindow					*bezel;
	SGHotKey					*mainHotKey;
	NSInteger					mainHotKeyCode; // the virtual key code of mainHotKey, or -1
	FCSettingsWindowController	*settingsWindowController;
	BOOL						isBezelDisplayed;
	BOOL						isBezelPinned; // Stays open when the shortcut's keys are let go: "stickyBezel", or a search
	NSString					*bezelSearch; // What was typed after F in the bezel, or nil while it shows no search field
	NSArray						*bezelSearchMatches; // The stack positions of the clippings that contain it, newest first
	NSUInteger					bezelSearchMatch; // The one of them the bezel shows
	NSString					*currentKeycodeCharacter;
    NSDateFormatter*            dateFormat;

    NSArray *settingsSyncList;

    FlycutOperator				*flycutOperator;

    // Status item -- the little icon in the menu bar
    NSStatusItem *statusItem;
    BOOL menuIconDisabled; // Option-click on the icon: Flycut ignores the clipboard
    // The menu attatched to same
    IBOutlet NSMenu *jcMenu;
    int jcMenuBaseItemsCount;
    IBOutlet NSSearchField *searchBox;
    NSResponder *menuFirstResponder;
    dispatch_queue_t menuQueue;
    NSRunningApplication *currentRunningApplication;
    BOOL statusMenuOpenPending; // Set between a click on the status item and the menu actually opening (we activate Flycut first).
    
    // A timer which will let us check the pasteboard;
    // this should default to every .5 seconds but be user-configurable
    NSTimer *pollPBTimer;
    // We want an interface to the pasteboard
    NSPasteboard *jcPasteboard;
    // Track the clipboard count so we only act when its contents change
    NSNumber *pbCount;
    //stores PasteboardCount for internal Flycut pasteboard actions so they don't trigger any events
    NSNumber *pbBlockCount;
    //Preferences
	NSDictionary *standardPreferences;
    int jcDisplayNum;
	BOOL needBezelUpdate;
	BOOL needMenuUpdate;
}

// Basic functionality
-(void) pollPB:(NSTimer *)timer;
-(void) addClipToPasteboard:(NSString*)pbFullText;
-(void) setPBBlockCount:(NSNumber *)newPBBlockCount;
-(void) hideApp;
-(void) fakeCommandV;
-(IBAction)clearClippingList:(id)sender;
-(IBAction)mergeClippingList:(id)sender;
-(void)controlTextDidChange:(NSNotification *)aNotification;
-(BOOL)control:(NSControl *)control textView:(NSTextView *)fieldEditor doCommandBySelector:(SEL)commandSelector;
-(IBAction)searchItems:(id)sender;

// Hotkey related
-(void)hitMainHotKey:(SGHotKey *)hotKey;

// Bezel related
-(void) updateBezel;
-(void) showBezel;
-(void) hideBezel;
-(void) processBezelKeyDown:(NSEvent *)theEvent;
-(void) processBezelMouseEvents:(NSEvent *)theEvent;
-(void) metaKeysReleased;
-(void) windowDidResignKey:(NSNotification *)notification;

// Menu related
-(void) updateMenu;
-(IBAction) processMenuClippingSelection:(id)sender;

// Settings related
-(IBAction) showPreferencePanel:(id)sender;
-(void) settingsDidChange:(NSString *)key;
-(void) toggleMainHotKey;

@end
