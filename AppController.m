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

#import "AppController.h"
#import "SGHotKey.h"
#import "SGHotKeyCenter.h"
#import "NSWindow+TrueCenter.h"
#import "Flycut-Swift.h"
#import "MJCloudKitUserDefaultsSync/MJCloudKitUserDefaultsSync.h"
#import <ApplicationServices/ApplicationServices.h>
#import <CoreFoundation/CoreFoundation.h>
#import <ServiceManagement/ServiceManagement.h>
#import <Carbon/Carbon.h>

@interface AppController () <FCSettingsDelegate>
@end

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
// Removes this app's entry from the login items list (the old API, which Flycut 1 used through
// UKLoginItemRegistry) and returns whether there was one.
static BOOL FCRemoveFlycut1LoginItem(void)
{
	BOOL found = NO;
	NSString *appPath = [[[[NSBundle mainBundle] bundleURL] URLByResolvingSymlinksInPath] path];
	LSSharedFileListRef list = LSSharedFileListCreate(NULL, kLSSharedFileListSessionLoginItems, NULL);
	if ( list ) {
		UInt32 seed = 0;
		NSArray *items = [(NSArray *)LSSharedFileListCopySnapshot(list, &seed) autorelease];
		for ( id item in items ) {
			LSSharedFileListItemRef itemRef = (LSSharedFileListItemRef)item;
			CFURLRef url = LSSharedFileListItemCopyResolvedURL(itemRef, kLSSharedFileListNoUserInteraction | kLSSharedFileListDoNotMountVolumes, NULL);
			if ( url ) {
				if ( [[[(NSURL *)url URLByResolvingSymlinksInPath] path] isEqualToString:appPath] ) {
					found = YES;
					LSSharedFileListItemRemove(list, itemRef);
				}
				CFRelease(url);
			}
		}
		CFRelease(list);
	}
	return found;
}

#pragma clang diagnostic pop

// Whether a key typed text: no control characters such as Return, Tab or Esc, and no function keys
// such as the arrows.
static BOOL FCIsTypedText(NSString *characters)
{
	if ( [characters length] == 0 )
		return NO;
	for ( NSUInteger i = 0; i < [characters length]; i++ ) {
		unichar c = [characters characterAtIndex:i];
		if ( c < 0x20 || c == 0x7F || ( c >= 0xF700 && c <= 0xF8FF ) )
			return NO;
	}
	return YES;
}

@implementation AppController

- (id)init
{
	[[NSUserDefaults standardUserDefaults] registerDefaults:[NSDictionary dictionaryWithObjectsAndKeys:
		[NSDictionary dictionaryWithObjects:[NSArray arrayWithObjects:[NSNumber numberWithInt:9],[NSNumber numberWithLong:1179648],nil] forKeys:[NSArray arrayWithObjects:@"keyCode",@"modifierFlags",nil]],
		@"ShortcutRecorder mainHotkey",
		[NSNumber numberWithInt:10],
		@"displayNum",
		[NSNumber numberWithInt:40],
		@"displayLen",
		[NSNumber numberWithFloat:.25],
		@"bezelAlpha",
		[NSNumber numberWithBool:NO],
		@"stickyBezel",
		[NSNumber numberWithBool:NO],
		@"wraparoundBezel",
		[NSNumber numberWithBool:NO],// No by default
		@"loadOnStartup",
        // Flycut new options
        [NSNumber numberWithFloat:500.0],
        @"bezelWidth",
        [NSNumber numberWithFloat:320.0],
        @"bezelHeight",
        [NSNumber numberWithBool:NO],
        @"popUpAnimation",
        [NSNumber numberWithBool:YES],
        @"displayClippingSource",
        [NSNumber numberWithBool:NO],
        @"saveForgottenClippings",
        [NSNumber numberWithBool:NO],
        @"suppressAccessibilityAlert",
        nil]];

	/* For testing, the ability to force initial values of the sync settings:
	[[NSUserDefaults standardUserDefaults] setValue:[NSNumber numberWithBool:NO]
											 forKey:@"syncSettingsViaICloud"];
	[[NSUserDefaults standardUserDefaults] setValue:[NSNumber numberWithBool:NO]
											 forKey:@"syncClippingsViaICloud"];*/

	settingsSyncList = @[@"displayNum",
						 @"displayLen",
						 @"bezelAlpha",
						 @"stickyBezel",
						 @"wraparoundBezel",
						 @"loadOnStartup",
						 @"bezelWidth",
						 @"bezelHeight",
						 @"popUpAnimation",
						 @"displayClippingSource",
						 @"saveForgottenClippings",
                         @"suppressAccessibilityAlert",
                        ];
	[settingsSyncList retain];

	menuQueue = dispatch_queue_create(@"com.Flycut.menuUpdateQueue", DISPATCH_QUEUE_SERIAL);

	return [super init];
}

- (void)registerOrDeregisterICloudSync
{
	if ( [FCICloud isAvailable] && [[NSUserDefaults standardUserDefaults] boolForKey:@"syncSettingsViaICloud"] ) {
		[[MJCloudKitUserDefaultsSync sharedSync] removeNotificationsFor:MJSyncNotificationChanges forTarget:self];
		[[MJCloudKitUserDefaultsSync sharedSync] addNotificationFor:MJSyncNotificationChanges withSelector:@selector(checkPreferencesChanges:) withTarget: self];
		// Not registering for conflict notifications, since we just sync settings, and if the settings are conflictingly adjusted simultaneously on two systems there is nothing to say which setting is better.

		[[MJCloudKitUserDefaultsSync sharedSync] startWithKeyMatchList:settingsSyncList
					withContainerIdentifier:kiCloudId];
	}
	else {
		[[MJCloudKitUserDefaultsSync sharedSync] stopForKeyMatchList:settingsSyncList];

		[[MJCloudKitUserDefaultsSync sharedSync] removeNotificationsFor:MJSyncNotificationChanges forTarget:self];
	}

	[flycutOperator registerOrDeregisterICloudSync];
}

- (void)showAccessibilityAlert {
    BOOL suppressAlert = [[NSUserDefaults standardUserDefaults] boolForKey:@"suppressAccessibilityAlert"];
    NSDictionary* options = @{(id) (kAXTrustedCheckOptionPrompt): @NO};
    if (!suppressAlert && AXIsProcessTrustedWithOptions != NULL && !AXIsProcessTrustedWithOptions((CFDictionaryRef) (options))) {
        NSAlert *alert = [NSAlert alertWithMessageText:@"Allow Flycut to paste" defaultButton:@"Open System Settings" alternateButton:nil otherButton:nil informativeTextWithFormat:@"Flycut pastes by pressing ⌘V for you, which macOS allows only with Accessibility access. Switch on Flycut in System Settings > Privacy & Security > Accessibility."];
        alert.showsSuppressionButton = YES;
        [alert runModal];
        if (alert.suppressionButton.state == NSOnState) {
            [[NSUserDefaults standardUserDefaults] setValue:[NSNumber numberWithBool:YES]
                                                     forKey:@"suppressAccessibilityAlert"];
        }
        NSString *urlString = @"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility";
        [[NSWorkspace sharedWorkspace] openURL:[NSURL URLWithString:urlString]];
    }
}


- (void)showOldOSXAlert {
#ifdef SANDBOXING
    NSOperatingSystemVersion ver = [[NSProcessInfo processInfo] operatingSystemVersion];
    if (ver.majorVersion == 10 && ver.minorVersion <= 13) {
        BOOL suppressAlert = [[NSUserDefaults standardUserDefaults] boolForKey:@"suppressOldOSXAlert"];
        if (!suppressAlert) {
            NSAlert *alert = [NSAlert alertWithMessageText:@"Flycut" defaultButton:@"OK" alternateButton:nil otherButton:nil informativeTextWithFormat:@"Unfortunatly due to some app sandbox security restrictions from Apple Flycut may not correctly function on MacOSX 10.13 or lower. You can download non sandboxed version here: https://github.com/TermiT/Flycut/releases"];
            alert.showsSuppressionButton = YES;
            [alert runModal];
            if (alert.suppressionButton.state == NSOnState) {
                [[NSUserDefaults standardUserDefaults] setValue:[NSNumber numberWithBool:YES]
                                                         forKey:@"suppressOldOSXAlert"];
            }
        }
    }
#endif
}



- (void)awakeFromNib
{
	// Initialize the FlycutOperator
	flycutOperator = [[FlycutOperator alloc] init];
	flycutOperator.delegate = self;
	[flycutOperator setClippingsStoreDelegate:self];
	// Flycut 2 has no setting for these: it saves the history after each change, and has no favorites.
	[[NSUserDefaults standardUserDefaults] setInteger:2 forKey:@"savePreference"];
	[flycutOperator awakeFromNibDisplaying:[[NSUserDefaults standardUserDefaults] integerForKey:@"displayNum"]
						 withDisplayLength:[[NSUserDefaults standardUserDefaults] integerForKey:@"displayLen"]
						  withSaveSelector:@selector(savePreferencesOnDict:)
								 forTarget:self];
	[flycutOperator forgetFavorites];

	// Set up the bezel window
	[self setupBezel];

	// Set up the bezel date formatter
	dateFormat = [[NSDateFormatter alloc] init];
	// "Today at 11:05", in the user's language and format
	[dateFormat setDateStyle:NSDateFormatterMediumStyle];
	[dateFormat setTimeStyle:NSDateFormatterShortStyle];
	[dateFormat setDoesRelativeDateFormatting:YES];

	// Create our pasteboard interface
    jcPasteboard = [NSPasteboard generalPasteboard];
    [jcPasteboard declareTypes:[NSArray arrayWithObject:NSStringPboardType] owner:nil];
    pbCount = [[NSNumber numberWithInt:[jcPasteboard changeCount]] retain];

	// Build the statusbar menu
    statusItem = [[[NSStatusBar systemStatusBar]
            statusItemWithLength:NSVariableStatusItemLength] retain];
    [self updateMenuIcon];
    // The menu is not attached to the status item permanently.  The search field only works while Flycut is the
    // active application, and activating while the menu is already tracking closes it (and on macOS 27 reopening it
    // flashes the icon and the menu).  So the click action activates Flycut first and opens the menu afterwards.
    [[statusItem button] setTarget:self];
    [[statusItem button] setAction:@selector(statusItemClicked:)];
    [[statusItem button] sendActionOn:(NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp)];
    [jcMenu setDelegate:self];
    jcMenuBaseItemsCount = [[[[jcMenu itemArray] reverseObjectEnumerator] allObjects] count];
    [self addMenuSymbols];
    [statusItem setEnabled:YES];

    // If our preferences indicate that we are saving, we may have loaded the dictionary from the
    // saved plist and should update the menu.
	if ( [[NSUserDefaults standardUserDefaults] integerForKey:@"savePreference"] >= 1 ) {
        [self updateMenu];
	}

	// Build our listener timer
	NSDate *oneSecondFromNow = [NSDate dateWithTimeIntervalSinceNow:1.0];
	pollPBTimer = [[NSTimer alloc] initWithFireDate:oneSecondFromNow
										   interval:(1.0)
											 target:self
										   selector:@selector(pollPB:)
										   userInfo:nil
											repeats:YES];
	// Assign it to NSRunLoopCommonModes so that it will still poll while the menu is open.  Using a simple NSTimer scheduledTimerWithTimeInterval: would result in polling that stops while the menu is active.  In the past this was okay but with Universal Clipboard a new clipping an arrive while the user has the menu open.
	[[NSRunLoop currentRunLoop] addTimer:pollPBTimer forMode:NSRunLoopCommonModes];

    // Finish up
    pbBlockCount = [[NSNumber numberWithInt:0] retain];
    [pollPBTimer fire];
    
    
    // Open at login is the app's own login item now (SMAppService), which the Settings switch controls. Flycut 1
    // kept it in the login items list, or in a helper app in its sandboxed builds, and stored the choice as
    // loadOnStartup: move the choice over once. The list entry goes first. macOS counts it as the app's own login
    // item, so while it is there the app looks registered, and removing it afterwards leaves no login item at all.
    if ( ![[NSUserDefaults standardUserDefaults] boolForKey:@"loginItemMigrated"] ) {
        if ( FCRemoveFlycut1LoginItem() )
            [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"loadOnStartup"];
        [FCLoginItem migrateIfNeeded];
    }

    [self registerOrDeregisterICloudSync];

    [NSApp activateIgnoringOtherApps: YES];
    
    // Check if the app has Accessibility permission
    [self showAccessibilityAlert];
    [self showOldOSXAlert];
}

-(void)savePreferencesOnDict:(NSMutableDictionary *)saveDict
{
	[saveDict setObject:[NSNumber numberWithInt:[[NSUserDefaults standardUserDefaults] integerForKey:@"displayLen"]]
				 forKey:@"displayLen"];
	[saveDict setObject:[NSNumber numberWithInt:[[NSUserDefaults standardUserDefaults] integerForKey:@"displayNum"]]
				 forKey:@"displayNum"];
}

-(void)statusItemClicked:(id)sender
{
    NSEvent *event = [NSApp currentEvent];
    if([event modifierFlags] & NSAlternateKeyMask) {
        // Option-click toggles the "disabled" state instead of opening the menu.
        bool disableStore = [self toggleMenuIconDisabled];
        if (!disableStore)
        {
            // Update the pbCount so we don't enable and have it immediately copy the thing the user was trying to avoid.
            // Code copied from pollPB, which is disabled at this point, so the "should be okay" should still be okay.
            
            // Reload pbCount with the current changeCount
            // Probably poor coding technique, but pollPB should be the only thing messing with pbCount, so it should be okay
            [pbCount release];
            pbCount = [[NSNumber numberWithInt:[jcPasteboard changeCount]] retain];
        }
        [flycutOperator setDisableStoreTo:disableStore];
        return;
    }

    if ( statusMenuOpenPending )
        return;
    statusMenuOpenPending = YES;

    if ( [NSApp isActive] )
    {
        // Open outside of the button's action so the click is fully processed first.
        [self performSelector:@selector(openStatusItemMenu) withObject:nil afterDelay:0.0 inModes:[NSArray arrayWithObject:NSRunLoopCommonModes]];
    }
    else
    {
        // We need to do a little trick to get the search box functional: Flycut has to be the active application for the
        // search field to become firstResponder, so activate first and open the menu once that has happened.
        [currentRunningApplication release];
        currentRunningApplication = [[[NSWorkspace sharedWorkspace] frontmostApplication] retain]; // Remember what app we came from.
        [NSApp activateIgnoringOtherApps: YES];
        // applicationDidBecomeActive: opens the menu as soon as the activation lands.  The delayed call is the fallback for
        // when activation is refused (macOS 27 can do that), so the menu opens regardless, just without search focus.
        [self performSelector:@selector(openStatusItemMenu) withObject:nil afterDelay:0.3 inModes:[NSArray arrayWithObject:NSRunLoopCommonModes]];
    }
}

- (void)applicationDidBecomeActive:(NSNotification *)notification
{
    if ( statusMenuOpenPending )
    {
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(openStatusItemMenu) object:nil];
        [self performSelector:@selector(openStatusItemMenu) withObject:nil afterDelay:0.0 inModes:[NSArray arrayWithObject:NSRunLoopCommonModes]];
    }
}

- (void)openStatusItemMenu
{
    if ( !statusMenuOpenPending )
        return;
    statusMenuOpenPending = NO;
    // Attach the menu just for this click; performClick: opens it like a real click would and returns once it closes.
    [statusItem setMenu:jcMenu];
    [[statusItem button] performClick:nil];
    [statusItem setMenu:nil];
}

-(void)menuWillOpen:(NSMenu *)menu
{
    // Flycut was activated by statusItemClicked: before the menu opened, so just set the first responder once the menu is up.
    [self performSelector:@selector(activateSearchBox) withObject:nil afterDelay:0.2 inModes:[NSArray arrayWithObject:NSRunLoopCommonModes]];
}

-(void)menuDidClose:(NSMenu *)menu
{
    // The method the menu triggers may clear currentRunningApplication, but that method won't be called until after the menu has closed.  Queue a call to the reactivate method that will come up after the method resulting from the menu.
    [self performSelector:@selector(reactivateCurrentRunningApplication) withObject:nil afterDelay:0.0 inModes:[NSArray arrayWithObject:NSRunLoopCommonModes]];
    // Empty the search field for the next time, once a chosen clipping (which needs the search) is pasted.
    [self performSelector:@selector(updateMenu) withObject:nil afterDelay:0.0 inModes:[NSArray arrayWithObject:NSRunLoopCommonModes]];
}

-(void)reactivateCurrentRunningApplication
{
    // Return focus to application that the menu search box stole from.
    if ( nil != currentRunningApplication )
    {
        // But only if the bezel hasn't opened since the menu closed.  This happens if the bezel hotkey is pressed while the menu is open.  The bezel won't display until the menu closes, but will then display.
        if (!isBezelDisplayed)
            [currentRunningApplication activateWithOptions: NSApplicationActivateIgnoringOtherApps];
        // Paste from the bezel in this scenario works fine, so release and forget this resource in both cases.
        [currentRunningApplication release];
        currentRunningApplication = nil;
    }
}

-(bool)toggleMenuIconDisabled
{
    // Toggles the "disabled" look of the menu icon.  Returns if the icon looks disabled or not, allowing the caller to decide if anything is actually being disabled or if they just wanted the icon to be a status display.
    menuIconDisabled = !menuIconDisabled;
    [self updateMenuIcon];
    return menuIconDisabled;
}


- (void)activateSearchBox
{
    menuFirstResponder = [[searchBox window] firstResponder]; // So we can return control to normal menu function if the user presses an arrow key.
    [[searchBox window] makeFirstResponder:searchBox]; // So the search box works.
}

-(void) setupBezel
{
    NSRect windowFrame = NSMakeRect(0, 0,
                                    [[NSUserDefaults standardUserDefaults] floatForKey:@"bezelWidth"],
                                    [[NSUserDefaults standardUserDefaults] floatForKey:@"bezelHeight"]);
    bezel = [[BezelWindow alloc] initWithContentRect:windowFrame
                                           styleMask:NSWindowStyleMaskBorderless
                                             backing:NSBackingStoreBuffered
                                               defer:NO
                                          showSource:[[NSUserDefaults standardUserDefaults] boolForKey:@"displayClippingSource"]];

    [bezel trueCenter];
    [bezel setDelegate:self];
}

// Gives the bezel the look and size from the Settings window.
-(void) applyBezelSettings
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [bezel setAlpha:[defaults floatForKey:@"bezelAlpha"]];
    [bezel setShowSource:[defaults boolForKey:@"displayClippingSource"]];
    [bezel setBezelSize:NSMakeSize([defaults floatForKey:@"bezelWidth"], [defaults floatForKey:@"bezelHeight"])];
    [bezel trueCenter];
}


-(void) updateMenuIcon
{
    [[statusItem button] setTitle:@""];
    [[statusItem button] setImage:[FCMenuIcons statusImageWithPaused:menuIconDisabled]];
}

// SF Symbols for the fixed items of the status menu, as in the menus of macOS 26.
- (void)addMenuSymbols
{
    for ( NSMenuItem *item in [jcMenu itemArray] ) {
        SEL action = [item action];
        NSString *symbol = nil;
        if ( action == @selector(clearClippingList:) )
            symbol = @"trash";
        else if ( action == @selector(mergeClippingList:) )
            symbol = @"arrow.trianglehead.merge";
        else if ( action == @selector(showPreferencePanel:) )
            symbol = @"gearshape";
        else if ( action == @selector(terminate:) )
            symbol = @"power";
        if ( symbol )
            [FCMenuIcons setSymbol:symbol on:item];
    }
}


-(NSDictionary*) checkPreferencesChanges:(NSDictionary*)changes
{
	if ( [changes valueForKey:@"rememberNum"] )
		[self checkRememberNumPref:[[NSUserDefaults standardUserDefaults] integerForKey:@"rememberNum"]
				   forPrimaryStore:YES];
	return nil;
}

-(int) checkRememberNumPref:(int)newRemember forPrimaryStore:(BOOL) isPrimaryStore
{
	int oldRemember = [flycutOperator rememberNum];
	int setRemember = [flycutOperator setRememberNum:newRemember forPrimaryStore:isPrimaryStore];

	if ( isPrimaryStore )
	{
		if ( setRemember == oldRemember )
		{
			[self updateMenu];
		}
		else if ( setRemember < oldRemember )
		{
			// Trim down the number displayed in the menu if it is greater than the new
			// number to remember.
			if ( isPrimaryStore ) {
				if ( setRemember < [[NSUserDefaults standardUserDefaults] integerForKey:@"displayNum"] ) {
					[[NSUserDefaults standardUserDefaults] setValue:[NSNumber numberWithInt:setRemember]
															 forKey:@"displayNum"];
					[self updateMenu];
				}
			}
		}
	}
	return setRemember;
}

-(IBAction) showPreferencePanel:(id)sender
{
    [currentRunningApplication release];
    currentRunningApplication = nil; // So it doesn't get pulled foreground atop the Settings window.
    if ( nil == settingsWindowController )
        settingsWindowController = [[FCSettingsWindowController alloc] initWithDelegate:self];
    [flycutOperator willShowPreferences];
    [settingsWindowController showSettings];
}

#pragma mark Settings window

// The Settings window has changed the setting stored under this key.
- (void)settingsDidChange:(NSString *)key
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if ( [key isEqualToString:@"ShortcutRecorder mainHotkey"] )
        [self toggleMainHotKey];
    else if ( [key isEqualToString:@"rememberNum"] )
        [self checkRememberNumPref:(int)[defaults integerForKey:key] forPrimaryStore:YES];
    else if ( [key isEqualToString:@"displayNum"] )
        [self updateMenu];
    else if ( [key isEqualToString:@"bezelAlpha"] || [key isEqualToString:@"bezelWidth"]
             || [key isEqualToString:@"bezelHeight"] || [key isEqualToString:@"displayClippingSource"] )
        [self applyBezelSettings];
    else if ( [key isEqualToString:@"syncSettingsViaICloud"] )
        [self toggleICloudSyncSettings];
    else if ( [key isEqualToString:@"syncClippingsViaICloud"] )
        [self toggleICloudSyncClippings];
}


- (void)restoreStashedStoreAndUpdate
{
    if ([flycutOperator restoreStashedStore])
    {
        [self updateBezel];
    }
}

- (void)pasteFromStack
{
	// The bezel shows no clipping when none contains the search.
	if ( [self bezelSearchFoundNothing] )
		return;
	NSString *content = [flycutOperator getPasteFromStackPosition];
	if ( nil != content ) {
		[self addClipToPasteboard:content];
		[self performSelector:@selector(hideApp) withObject:nil afterDelay:0.2];
		[self performSelector:@selector(fakeCommandV) withObject:nil afterDelay:0.2];
	} else {
		[self performSelector:@selector(hideApp) withObject:nil afterDelay:0.2];
	}
    [self restoreStashedStoreAndUpdate];
}

- (void)pasteIndexAndUpdate:(int) position {
    // If there is an active search, we need to map the menu index to the stack position.
    NSString* search = [searchBox stringValue];
    if ( nil != search && 0 != search.length )
    {
        NSArray *mapping = [flycutOperator previousIndexes:[[NSUserDefaults standardUserDefaults] integerForKey:@"displayNum"] containing:search];
        position = [mapping[position] intValue];
    }

    NSString *content = [flycutOperator getPasteFromIndex: position];
    if ( nil != content )
    {
        [self addClipToPasteboard:content];
        [self updateMenu];
	}
}

- (void)metaKeysReleased
{
	if ( ! isBezelPinned ) {
		[self pasteFromStack];
	}
}

- (void)windowDidResignKey:(NSNotification *)notification {
	// Once the bezel loses key it stops getting flagsChanged:, so the modifier release never arrives; hide it (like Esc) or it stays stuck on screen.
	// https://github.com/TermiT/Flycut/issues/201
	if ( isBezelDisplayed ) {
		[self hideApp];
	}
}

-(void)fakeKey:(NSNumber*) keyCode withCommandFlag:(BOOL) setFlag
	/*" +fakeKey synthesizes keyboard events. "*/
{     
    CGEventSourceRef sourceRef = CGEventSourceCreate(kCGEventSourceStateCombinedSessionState);
    if (!sourceRef)
    {
        DLog(@"No event source");
        return;
    }
    CGKeyCode veeCode = (CGKeyCode)[keyCode intValue];
    CGEventRef eventDown = CGEventCreateKeyboardEvent(sourceRef, veeCode, true);
    if ( setFlag )
        CGEventSetFlags(eventDown, kCGEventFlagMaskCommand|0x000008); // some apps want bit set for one of the command keys
    CGEventRef eventUp = CGEventCreateKeyboardEvent(sourceRef, veeCode, false);
    CGEventPost(kCGHIDEventTap, eventDown);
    CGEventPost(kCGHIDEventTap, eventUp);
    CFRelease(eventDown);
    CFRelease(eventUp);
    CFRelease(sourceRef);
}

/*" +fakeCommandV synthesizes keyboard events for Cmd-v Paste shortcut. "*/
-(void)fakeCommandV { [self fakeKey:@(kVK_ANSI_V) withCommandFlag:TRUE]; }

/*" +fakeDownArrow synthesizes keyboard events for the down-arrow key. "*/
-(void)fakeDownArrow { [self fakeKey:@125 withCommandFlag:FALSE]; }

/*" +fakeUpArrow synthesizes keyboard events for the up-arrow key. "*/
-(void)fakeUpArrow { [self fakeKey:@126 withCommandFlag:FALSE]; }

// Perform the search and display updated results when the user types.
-(void)controlTextDidChange:(NSNotification *)aNotification
{
    NSString* search = [searchBox stringValue];
    [self updateMenuContaining:search];
}

// Perform the search and display updated results when the search field performs its action.
-(IBAction)searchItems:(id)sender
{
    NSString* search = [searchBox stringValue];
    [self updateMenuContaining:search];
}

// Catch keystrokes in the search field and look for arrows.
-(BOOL)control:(NSControl *)control textView:(NSTextView *)fieldEditor doCommandBySelector:(SEL)commandSelector
{
    if( commandSelector == @selector(moveUp:) )
    {
        [[searchBox window] makeFirstResponder:menuFirstResponder];
        [self fakeUpArrow];
        return YES;    // We handled this command; don't pass it on
    }
    if( commandSelector == @selector(moveDown:) )
    {
        [[searchBox window] makeFirstResponder:menuFirstResponder];
        [self fakeDownArrow];
        return YES;    // We handled this command; don't pass it on
    }

    return NO;    // Default handling of the command
}

-(void)pollPB:(NSTimer *)timer
{
    NSString *type = [jcPasteboard availableTypeFromArray:[NSArray arrayWithObject:NSStringPboardType]];
    if ( [pbCount intValue] != [jcPasteboard changeCount] && ![flycutOperator storeDisabled] ) {
        // Reload pbCount with the current changeCount
        // Probably poor coding technique, but pollPB should be the only thing messing with pbCount, so it should be okay
        [pbCount release];
        pbCount = [[NSNumber numberWithInt:[jcPasteboard changeCount]] retain];
        if ( type != nil ) {
			NSRunningApplication *currRunningApp = nil;
			for (NSRunningApplication *currApp in [[NSWorkspace sharedWorkspace] runningApplications])
				if ([currApp isActive])
					currRunningApp = currApp;
			bool largeCopyRisk = nil != currRunningApp && [[currRunningApp localizedName] rangeOfString:@"Remote Desktop Connection"].location != NSNotFound;

			// Microsoft's Remote Desktop Connection has an issue with large copy actions, which appears to be in the time it takes to transer them over the network.  The copy starts being registered with OS X prior to completion of the transfer, and if the active application changes during the transfer the copy will be lost.  Indicate this time period by toggling the menu icon at the beginning of all RDC trasfers and back at the end.  Apple's Screen Sharing does not demonstrate this problem.
			if (largeCopyRisk)
				[self toggleMenuIconDisabled];

			// In case we need to do a status visual, this will be dispatched out so our thread isn't blocked.
			dispatch_queue_t queue = dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0);
			dispatch_async(queue, ^{

				// This operation blocks until the transfer is complete, though it was was here before the RDC issue was discovered.  Convenient.
                NSString *contents = [jcPasteboard stringForType:type];

				// Toggle back if dealing with the RDC issue.
				if (largeCopyRisk) {
					dispatch_async(dispatch_get_main_queue(), ^{
						[self toggleMenuIconDisabled];
					});
				}

				if ( contents == nil || [flycutOperator shouldSkip:contents ofType:[jcPasteboard availableTypeFromArray:[NSArray arrayWithObject:NSStringPboardType]] fromAvailableTypes:[jcPasteboard types]] ) {
                   DLog(@"Contents: Empty or skipped");
               } else {
                   // Dispatch back to main queue to safely modify the clipping store and update UI.
                   // jcList (NSMutableArray) is not thread-safe, and concurrent access from this
                   // background queue and the main thread (e.g. showing the bezel) causes crashes.
                   dispatch_async(dispatch_get_main_queue(), ^{
                       if ( ! [pbCount isEqualTo:pbBlockCount] ) {
                           [flycutOperator addClipping:contents ofType:type fromApp:[currRunningApp localizedName] withAppBundleURL:currRunningApp.bundleURL.path target:self clippingAddedSelector:@selector(updateMenu)];
                       }
                   });
               }
            });
        } 
    }
}

// The keys in the bezel: the shortcut and ↓ go to the next clipping, ↑ (or the shortcut with ⇧)
// to the one before, Return or Enter pastes the one shown and Esc closes the bezel. Typing searches
// the history, and ⌫ takes back the last character typed.
- (void)processBezelKeyDown:(NSEvent *)theEvent {
	// AppControl should only be getting these directly from bezel via delegation
	if ([theEvent type] != NSEventTypeKeyDown)
		return;
	if ([[theEvent charactersIgnoringModifiers] length] == 0)
		return; // a dead key
	unichar pressed = [[theEvent charactersIgnoringModifiers] characterAtIndex:0];
	NSUInteger modifiers = [theEvent modifierFlags];
	// The shortcut's key with ⌘, ⌥ or ⌃ goes through the clippings. Without them it is a letter to
	// search for, unless it types none, as a function key does.
	if ( [theEvent keyCode] == mainHotKeyCode
		&& ( ( modifiers & ( NSEventModifierFlagCommand | NSEventModifierFlagOption | NSEventModifierFlagControl ) )
			|| !FCIsTypedText([theEvent characters]) ) ) {
		if ( modifiers & NSEventModifierFlagShift )
			[self stackUp];
		else
			[self stackDown];
		return;
	}
	switch ( pressed ) {
		case 0x1B: // Esc
			[self hideApp];
			return;
		case 0xD: // Return
		case 0x3: // Enter
			[self pasteFromStack];
			return;
		case NSUpArrowFunctionKey:
		case NSLeftArrowFunctionKey:
			[self stackUp];
			return;
		case NSDownArrowFunctionKey:
		case NSRightArrowFunctionKey:
			[self stackDown];
			return;
		case NSHomeFunctionKey:
			[self stackToNewest];
			return;
		case NSEndFunctionKey:
			[self stackToOldest];
			return;
		case NSBackspaceCharacter:
		case NSDeleteCharacter:
			// Never removes a clipping.
			if ( [bezelSearch length] > 0 ) {
				NSRange last = [bezelSearch rangeOfComposedCharacterSequenceAtIndex:[bezelSearch length] - 1];
				[self setBezelSearch:[bezelSearch substringToIndex:last.location]];
			}
			return;
	}
	// Text, also with ⌘ or ⌃ still held from the shortcut: then the characters without them.
	NSString *typed = ( modifiers & ( NSEventModifierFlagCommand | NSEventModifierFlagControl ) )
		? [theEvent charactersIgnoringModifiers] : [theEvent characters];
	if ( !FCIsTypedText(typed) )
		return;
	// From the first character on, the bezel stays open when the shortcut's keys are let go, as
	// with "stickyBezel", until a clipping is pasted or the bezel closes.
	isBezelPinned = YES;
	[self setBezelSearch:[( bezelSearch ? bezelSearch : @"" ) stringByAppendingString:typed]];
}

// Sets what was typed in the search field, nil to hide the field, and shows the newest clipping
// that contains it.
- (void)setBezelSearch:(NSString *)search
{
	[bezelSearch release];
	bezelSearch = [search copy];
	[self findBezelSearchMatchesKeepingShown:NO];
	[self showStackPositionInBezel];
}

// Finds the clippings that contain the search and moves to one of them: the newest, or with
// keepsShown, the one shown if it still contains the search (after the history changed).
- (void)findBezelSearchMatchesKeepingShown:(BOOL)keepsShown
{
	[bezelSearchMatches release];
	bezelSearchMatches = nil;
	bezelSearchMatch = 0;
	if ( [bezelSearch length] == 0 )
		return;
	bezelSearchMatches = [[flycutOperator previousIndexes:[flycutOperator jcListCount] containing:bezelSearch] retain];
	if ( [bezelSearchMatches count] == 0 )
		return;
	NSUInteger shown = [bezelSearchMatches indexOfObject:@([flycutOperator stackPosition])];
	if ( keepsShown && shown != NSNotFound )
		bezelSearchMatch = shown;
	[flycutOperator setStackPositionTo:[bezelSearchMatches[bezelSearchMatch] intValue]];
}

// Shows one of the clippings that contain the search, counted from the newest. Past either end it
// stops there, or with "wraparoundBezel" starts again at the other end, as without a search.
- (void)showBezelSearchMatch:(NSInteger)index
{
	NSInteger count = (NSInteger)[bezelSearchMatches count];
	if ( count == 0 )
		return;
	if ( [[NSUserDefaults standardUserDefaults] boolForKey:@"wraparoundBezel"] )
		index = ( index % count + count ) % count;
	else
		index = MIN(MAX(index, 0), count - 1);
	bezelSearchMatch = (NSUInteger)index;
	[flycutOperator setStackPositionTo:[bezelSearchMatches[bezelSearchMatch] intValue]];
	[self fillBezel];
}

// Whether something was typed in the bezel's search field and no clipping contains it.
- (BOOL)bezelSearchFoundNothing
{
	return [bezelSearch length] > 0 && [bezelSearchMatches count] == 0;
}

-(void) processBezelMouseEvents:(NSEvent *)theEvent {
    if (theEvent.type == NSScrollWheel) {
        if (theEvent.deltaY > 0.0f) {
            [self stackUp];
        } else if (theEvent.deltaY < 0.0f) {
            [self stackDown];
        }
    } else if (theEvent.type == NSLeftMouseUp && theEvent.clickCount == 2) {
        [self pasteFromStack];
    }
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification
{
	// Enable notification from CloudKit
	[NSApp registerForRemoteNotificationTypes:NSRemoteNotificationTypeNone];// silent push notification!

	//Create our hot key
	[self toggleMainHotKey];
}

// Remote Notifications (APN, aka Push Notifications) are only available on apps distributed via the App Store.
// To support building for both distribution channels, include the following two methods to detect if Remote Notifications are available and inform MJCloudKitUserDefaultsSync.
- (void)application:(NSApplication *)application
didRegisterForRemoteNotificationsWithDeviceToken:(NSData *)deviceToken {
	// Forward the token to your provider, using a custom method.
	NSLog(@"Registered for remote notifications.");
	[[MJCloudKitUserDefaultsSync sharedSync] setRemoteNotificationsEnabled:YES];
}

- (void)application:(NSApplication *)application
didFailToRegisterForRemoteNotificationsWithError:(NSError *)error {
	NSLog(@"Remote notification support is unavailable due to error: %@", error);
	[[MJCloudKitUserDefaultsSync sharedSync] setRemoteNotificationsEnabled:NO];
}

- (void)application:(NSApplication *)application didReceiveRemoteNotification:(NSDictionary *)userInfo
{
	[flycutOperator checkCloudKitUpdates];
}

- (void) updateBezel
{
	// The history may have changed, and with it the clippings that contain the search.
	if ( [bezelSearch length] > 0 )
		[self findBezelSearchMatchesKeepingShown:YES];
	[self showStackPositionInBezel];
}

- (void) showStackPositionInBezel
{
	[flycutOperator adjustStackPositionIfOutOfBounds];
	if ([flycutOperator jcListCount] == 0) { // empty
		[bezel setSearch:bezelSearch];
		[bezel setText:@""];
		[bezel setCharString:@"Empty"];
        [bezel setSource:@""];
        [bezel setDate:@""];
        [bezel setSourceIcon:nil];
	}
	else { // normal
		[self fillBezel];
	}
}

- (void) showBezel
{
	if ( [flycutOperator stackPositionIsInBounds] ) {
		[self fillBezel];
	}
	NSRect mainScreenRect = [NSScreen mainScreen].visibleFrame;
	[bezel setFrame:NSMakeRect(mainScreenRect.origin.x + mainScreenRect.size.width/2 - bezel.frame.size.width/2,
							   mainScreenRect.origin.y + mainScreenRect.size.height/2 - bezel.frame.size.height/2,
							   bezel.frame.size.width,
							   bezel.frame.size.height) display:YES];
	if ([bezel respondsToSelector:@selector(setCollectionBehavior:)])
		[bezel setCollectionBehavior:NSWindowCollectionBehaviorCanJoinAllSpaces];
//	if ([[NSUserDefaults standardUserDefaults] boolForKey:@"popUpAnimation"])
//		[bezel makeKeyAndOrderFrontWithPopEffect];
//	else
    [bezel makeKeyAndOrderFront:self];
	isBezelDisplayed = YES;
}

- (void) hideBezel
{
	isBezelDisplayed = NO; // Before orderOut:, since that triggers windowDidResignKey:.
	[bezel orderOut:nil];
	// The next time, the bezel opens without the search field.
	[bezelSearch release];
	bezelSearch = nil;
	[bezelSearchMatches release];
	bezelSearchMatches = nil;
	[bezel setSearch:nil];
	[bezel setCharString:@"Empty"];
}

-(void)hideApp
{
	isBezelPinned = NO;
	[self hideBezel];
	[NSApp hide:self];
}

- (void) applicationWillResignActive:(NSApplication *)app; {
	// This should be hidden anyway, but just in case it's not.
	[self hideBezel];
}


- (void)hitMainHotKey:(SGHotKey *)hotKey
{
	if ( ! isBezelDisplayed ) {
		//Do NOT activate the app so focus stays on app the user is interacting with
		//https://github.com/TermiT/Flycut/issues/45
		//[NSApp activateIgnoringOtherApps:YES];
		// Not pinned by a search that ended without hideApp.
		isBezelPinned = [[NSUserDefaults standardUserDefaults] boolForKey:@"stickyBezel"];
		[self showBezel];
	} else {
		[self stackDown];
	}
}

- (void)toggleMainHotKey
{
	if (mainHotKey != nil)
	{
		[[SGHotKeyCenter sharedCenter] unregisterHotKey:mainHotKey];
		[mainHotKey release];
		mainHotKey = nil;
	}
	// The shortcut as ShortcutRecorder stored it: a key code and Cocoa modifier flags. Key code -1 is no shortcut.
	NSDictionary *stored = [[NSUserDefaults standardUserDefaults] dictionaryForKey:@"ShortcutRecorder mainHotkey"];
	mainHotKeyCode = stored ? [[stored objectForKey:@"keyCode"] integerValue] : -1;
	if ( mainHotKeyCode < 0 )
		return;
	NSUInteger flags = [[stored objectForKey:@"modifierFlags"] unsignedIntegerValue];
	mainHotKey = [[SGHotKey alloc] initWithIdentifier:@"mainHotKey"
											   keyCombo:[SGKeyCombo keyComboWithKeyCode:mainHotKeyCode
																			  modifiers:[FCKeyboard carbonModifiersFromCocoa:flags]]];
	[mainHotKey setName: @"Activate Flycut HotKey"]; //This is typically used by PTKeyComboPanel
	[mainHotKey setTarget: self];
	[mainHotKey setAction: @selector(hitMainHotKey:)];
	[[SGHotKeyCenter sharedCenter] registerHotKey:mainHotKey];
}


- (void)toggleICloudSyncSettings
{
	if ( [FCICloud isAvailable] && [[NSUserDefaults standardUserDefaults] boolForKey:@"syncSettingsViaICloud"] ) {
		NSAlert *alert = [[NSAlert alloc] init];
		[alert setMessageText:@"Warning"];
		[alert addButtonWithTitle:@"Ok"];
		[alert addButtonWithTitle:@"Cancel"];
		[alert setInformativeText:@"Enabling iCloud Settings Sync will overwrite local settings if your iCloud account already has Flycut settings.  If you have never enabled this in Flycut on any computer, your current settings will be retained and loaded into iCloud."];
		if ( [alert runModal] != NSAlertFirstButtonReturn )
		{
			[[NSUserDefaults standardUserDefaults] setValue:[NSNumber numberWithBool:NO]
													 forKey:@"syncSettingsViaICloud"];
		}
		[alert release];
		// Add option to overwrite iCloud.
	}

	[self registerOrDeregisterICloudSync];
}

- (void)toggleICloudSyncClippings
{
	if ( [FCICloud isAvailable] && [[NSUserDefaults standardUserDefaults] boolForKey:@"syncClippingsViaICloud"] ) {
		if ( [[NSUserDefaults standardUserDefaults] integerForKey:@"savePreference"] < 2 ) {
			// Must set syncClippingsViaICloud = 2
			NSAlert *alert = [[NSAlert alloc] init];
			[alert setMessageText:@"Settings Change"];
			[alert addButtonWithTitle:@"Ok"];
			[alert addButtonWithTitle:@"Cancel"];
			[alert setInformativeText:@"iCloud Clippings Sync will set 'Save: After each clip'."];
			if ( [alert runModal] == NSAlertFirstButtonReturn )
			{
				[[NSUserDefaults standardUserDefaults] setValue:[NSNumber numberWithInt:2]
														 forKey:@"savePreference"];
			} else {
				[[NSUserDefaults standardUserDefaults] setValue:[NSNumber numberWithBool:NO]
														 forKey:@"syncClippingsViaICloud"];
			}
			[alert release];
		}
	}

	[self registerOrDeregisterICloudSync];
}

-(IBAction)clearClippingList:(id)sender {
    int choice;
	
	[NSApp activateIgnoringOtherApps:YES];
    choice = NSRunAlertPanel(@"Clear the history?",
							 @"This removes all clippings from Flycut. You can't undo this.",
							 @"Clear", @"Cancel", nil);
	
    // on clear, zap the list and redraw the menu
    if ( choice == NSAlertDefaultReturn ) {
        [self restoreStashedStoreAndUpdate];
        [flycutOperator clearList];
        [self updateMenu];
		if ( [[NSUserDefaults standardUserDefaults] integerForKey:@"savePreference"] >= 1 ) {
			[flycutOperator saveEngine];
		}
		[bezel setText:@""];
    }
}

-(IBAction)mergeClippingList:(id)sender {
    [flycutOperator mergeList];
    [self updateMenu];
}

- (void)updateMenu {
    dispatch_async(dispatch_get_main_queue(), ^{
    if ( !statusItem || !statusItem.isEnabled )
        return;

        [self updateMenuContaining:nil];
        // Clear the search box whenever the is reason for updateMenu to be called, since the nil call will produce non-searched results.
        [searchBox setStringValue:@""];
        [[[searchBox cell] cancelButtonCell] performClick:self];
    });
}

- (void)updateMenuContaining:(NSString*)search {
	// Use GDC to prevent concurrent modification of the menu, since that would be messy.
	dispatch_async(dispatch_get_main_queue(), ^{
		[jcMenu setMenuChangedMessagesEnabled:NO];

		// The menu lists clippings only while something is typed in the search field, its first item: the
		// matches, newest first, go right under it.
		BOOL searching = ( nil != search && [search length] > 0 );
		NSArray *matches = searching
			? [flycutOperator previousDisplayStrings:[[NSUserDefaults standardUserDefaults] integerForKey:@"displayNum"] containing:search]
			: @[];

		int oldItems = (int)[[jcMenu itemArray] count] - jcMenuBaseItemsCount;
		for ( int i = 0; i < oldItems; i++ )
			[jcMenu removeItemAtIndex:1];

		if ( searching && [matches count] == 0 ) {
			NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:@"No clippings found" action:NULL keyEquivalent:@""];
			[item setEnabled:NO];
			[jcMenu insertItem:item atIndex:1];
			[item release];
		}
		for ( int i = 0; i < (int)[matches count]; i++ )
		{
			NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:[matches objectAtIndex:i]
														  action:@selector(processMenuClippingSelection:)
												   keyEquivalent:@""];
			[item setTarget:self];
			[item setEnabled:YES];
			[jcMenu insertItem:item atIndex:1 + i];
			[item release];
		}
	});
}

-(IBAction)processMenuClippingSelection:(id)sender
{
	// The search results come right after the search field, the menu's first item.
	int index = (int)[[sender menu] indexOfItem:sender] - 1;
	[self pasteIndexAndUpdate:index];

	// Paste it where the user was, as the bezel does.
	[self performSelector:@selector(hideApp) withObject:nil];
	[self performSelector:@selector(fakeCommandV) withObject:nil afterDelay:0.2];
}

-(void) setPBBlockCount:(NSNumber *)newPBBlockCount
{
    [newPBBlockCount retain];
    [pbBlockCount release];
    pbBlockCount = newPBBlockCount;
}

-(void)addClipToPasteboard:(NSString*)pbFullText
{
    NSArray *pbTypes;
    pbTypes = [NSArray arrayWithObjects:@"NSStringPboardType",NULL];
    
    [jcPasteboard declareTypes:pbTypes owner:NULL];
	
    [jcPasteboard setString:pbFullText forType:@"NSStringPboardType"];
    [self setPBBlockCount:[NSNumber numberWithInt:[jcPasteboard changeCount]]];
}

-(void) stackDown
{
	if ( [bezelSearch length] > 0 ) {
		[self showBezelSearchMatch:(NSInteger)bezelSearchMatch + 1];
		return;
	}
	if ( [flycutOperator setStackPositionToOneLessRecent] ) {
		[self fillBezel];
	}
}

-(void) fillBezel
{
    [bezel setSearch:bezelSearch]; // before the text, which starts where the search is found
    if ( [self bezelSearchFoundNothing] ) {
        [bezel setText:@""];
        [bezel setCharString:@"No clippings found"];
        [bezel setSource:@""];
        [bezel setDate:@""];
        [bezel setSourceIcon:nil];
        return;
    }
    FlycutClipping* clipping = [flycutOperator clippingAtStackPosition];
    [bezel setText:[NSString stringWithFormat:@"%@", [clipping contents]]];
    // While searching, the position among the clippings that contain the search.
    if ( [bezelSearch length] > 0 )
        [bezel setCharString:[NSString stringWithFormat:@"%d of %d", (int)bezelSearchMatch + 1, (int)[bezelSearchMatches count]]];
    else
        [bezel setCharString:[NSString stringWithFormat:@"%d of %d", [flycutOperator stackPosition] + 1, [flycutOperator jcListCount]]];
    NSString *localizedName = [clipping appLocalizedName];
    if ( nil == localizedName )
        localizedName = @"";
    NSString* dateString = @"";
    if ( [clipping timestamp] > 0)
        dateString = [dateFormat stringFromDate:[NSDate dateWithTimeIntervalSince1970: [clipping timestamp]]];
    NSImage* icon = nil;
    if (nil != [clipping appBundleURL])
        icon = [[NSWorkspace sharedWorkspace] iconForFile:[clipping appBundleURL]];
    else if ( [localizedName length] > 0 ) {
        // A clipping saved without where its app is: the icon of a running app with its name, such
        // as Flycut itself. The bezel shows a plain app icon for the others.
        for ( NSRunningApplication *app in [[NSWorkspace sharedWorkspace] runningApplications] ) {
            if ( [[app localizedName] isEqualToString:localizedName] && nil != [app icon] ) {
                icon = [app icon];
                break;
            }
        }
    }
    [bezel setSource:localizedName];
    [bezel setDate:dateString];
    [bezel setSourceIcon:icon];
}

-(void) stackUp
{
	if ( [bezelSearch length] > 0 ) {
		[self showBezelSearchMatch:(NSInteger)bezelSearchMatch - 1];
		return;
	}
	if ( [flycutOperator setStackPositionToOneMoreRecent] ) {
		[self fillBezel];
	}
}

// Home and End: the newest or the oldest clipping, or during a search the newest or the oldest found.
-(void) stackToNewest
{
	if ( [bezelSearch length] > 0 ) {
		[self showBezelSearchMatch:0];
		return;
	}
	if ( [flycutOperator setStackPositionToFirstItem] ) {
		[self fillBezel];
	}
}

-(void) stackToOldest
{
	if ( [bezelSearch length] > 0 ) {
		[self showBezelSearchMatch:(NSInteger)[bezelSearchMatches count] - 1];
		return;
	}
	if ( [flycutOperator setStackPositionToLastItem] ) {
		[self fillBezel];
	}
}

- (NSString*)alertWithMessageText:(NSString*)message informationText:(NSString*)information buttonsTexts:(NSArray*)buttons {
	NSAlert *alert = [[NSAlert alloc] init];
	[alert setMessageText:message];
	[buttons enumerateObjectsUsingBlock:^(id  _Nonnull obj, NSUInteger idx, BOOL * _Nonnull stop) {
		[alert addButtonWithTitle:obj];
	}];
	[alert setInformativeText:information];
	NSInteger result = [alert runModal];
	[alert release];
	if ( result < NSAlertFirstButtonReturn || result >= NSAlertFirstButtonReturn + [buttons count] )
		return nil;
	return buttons[result - NSAlertFirstButtonReturn];
}

- (void)beginUpdates {
	needBezelUpdate = NO;
	needMenuUpdate = NO;
}

- (void)endUpdates {
	DLog(@"ending updates");
	if ( needBezelUpdate && isBezelDisplayed )
		[self updateBezel];
	if ( needMenuUpdate )
	{
		DLog(@"launching updateMenu");
		// Timers attach to the run loop of the process, which isn't present on all processes, so we must dispatch to the main queue to ensure we have a run loop for the timer.
		dispatch_async(dispatch_get_main_queue(), ^{
			// Menu updates need to be in NSRunLoopCommonModes to reliably happen.
			[[NSRunLoop currentRunLoop] performSelector:@selector(updateMenu) target:self argument:nil order:0 modes:[NSArray arrayWithObject:NSRunLoopCommonModes]];
		});
	}
	needBezelUpdate = needMenuUpdate = NO;
}

- (void)insertClippingAtIndex:(int)index {
	[self noteChangeAtIndex:index];
}

- (void)deleteClippingAtIndex:(int)index {
	[self noteChangeAtIndex:index];
}

- (void)reloadClippingAtIndex:(int)index {
	[self noteChangeAtIndex:index];
}

- (void)moveClippingAtIndex:(int)index toIndex:(int)newIndex {
	[self noteChangeAtIndex:index];
	[self noteChangeAtIndex:newIndex];
}

- (void)noteChangeAtIndex:(int)index {
	// Always give bezel update, since the count may need updating and the possibility of concurrent user bezel navigation and store changes make need detection risky.
	needBezelUpdate = YES;
	if ( index < [[NSUserDefaults standardUserDefaults] integerForKey:@"displayNum"] )
		needMenuUpdate = YES;
}

- (void)applicationWillTerminate:(NSNotification *)notification {
	[flycutOperator applicationWillTerminate];
	//Unregister our hot key (not required)
	[[SGHotKeyCenter sharedCenter] unregisterHotKey: mainHotKey];
	[mainHotKey release];
	mainHotKey = nil;
	[self hideBezel];
	[[NSDistributedNotificationCenter defaultCenter]
		removeObserver:self
        		  name:@"AppleKeyboardPreferencesChangedNotification"
				object:nil];
	[[NSDistributedNotificationCenter defaultCenter]
		removeObserver:self
				  name:@"AppleSelectedInputSourcesChangedNotification"
				object:nil];
}

- (void) dealloc {
	[bezelSearch release];
	[bezelSearchMatches release];
	[bezel release];
	[settingsWindowController release];
	[super dealloc];
}


@end
