# Changelog

## 2.2.1 (2026-12-18)

### New

- **Show in menu bar** in Settings → General: turn it off to hide Flycut's menu bar icon. The shortcut still opens the popup, and opening Flycut again, for example in the Finder, shows Settings. Hiding the icon resumes Flycut if it was paused.
- Opening Flycut again while it runs shows Settings, also while the icon is shown.

## 2.2.0 (2026-12-17)

### Changed

- A new app icon: a stack of clippings, two red ones behind a white one, which has a line marked yellow like a match in the popup's search. The menu bar icon is the same stack in colour, crossed out while Flycut is paused.
- ← and → go through the clippings in the popup again, like ↑ and ↓. Home and End are back too: they show the newest and the oldest clipping, or during a search the newest and the oldest one found.
- Esc during a search in the popup ends the search instead of closing the popup. The arrow keys then go through all clippings again, starting at the one shown, and a second Esc closes the popup.

### Removed

- iCloud sync, which this build of Flycut could never use: its greyed-out section in Settings → Saving, and the CloudKit framework that the app embedded.
- The Apple Events entitlement and the text for its permission request. Flycut no longer sends Apple Events: the login item uses SMAppService, and pasting is a synthesized ⌘V.
- "Show the type of each copy in the history" in Settings → Privacy. It never showed the types an app uses, in Flycut 1 either: each copy added "NSStringPboardType" to the history. Flycut's own paste added it too, above the clipping just pasted, so with "Move a clipping to the top when you paste it" that clipping seemed to stay where it was.

## 2.1.0 (2026-12-17)

### New

- **Search in the popup:** type while the popup is open. It shows the newest clipping that contains the text, marked in yellow, and counts the clippings that contain it. ↑ and ↓ go through them, Return pastes the one shown and Esc closes the popup. From the first character on, the popup stays open when you let go of the keys.

### Changed

- The popup's header has the same height for every clipping, so the text no longer moves up or down from one clipping to the next. Where Flycut doesn't know the app's icon, the header shows the icon of a running app with that name, such as Flycut itself, or else a plain app icon. For a clipping from no app, the header stays empty.
- Enter pastes, like Return. It used to copy the clipping without pasting it.
- The popup's Width and Height are sliders without the size in points.

### Removed

- The popup's other keys, so that they can be typed into the search: J and K, 1 to 9 and 0, ← and →, Home and End, Page Up and Page Down, ⌫ (remove the clipping), S and ⇧S (save it as a text file) and ⌘, (Settings).
- "Save clippings to" in Settings → Saving, which only S used, and the list of keys in Settings → Popup.

### Fixed

- Each search in the menu leaked a copy of the history.

## 2.0.0 (2026-12-16)

The first release of this fork, for macOS 26 and later on Apple silicon. It's more than a new look: besides the Liquid Glass design, it revisits what Flycut does, its settings and its wording, with a simpler menu and fewer settings.

### New

- Settings in a SwiftUI window with five tabs: General, History, Saving, Popup and Privacy, with clearer wording. The window closes when you switch to another app.
- The popup that the shortcut opens (the bezel) is Liquid Glass. It shows which app a clipping came from and when it was copied. You can set its size and background, with a live preview.
- The menu bar menu searches the history: type, and the matching clippings show under the search field. Choosing one pastes it, as the popup does.
- The menu bar icon is the app icon in colour, crossed out while Flycut is paused (Option-click the icon).
- SF Symbols in the menu, and a new app icon made with Icon Composer.
- Open at login uses the macOS login items (SMAppService) and replaces Flycut 1's entry.
- The history is saved after each copy, so it survives a crash or a restart.

### Fixed

- The popup could stay on screen after it lost focus (upstream fix by Jack Freeman).
- A click on the menu bar icon makes Flycut active first, so the search field takes typing (upstream fix by Dmitrii Balabanov).
- Release builds ignored the folders chosen for text files and always saved to the Desktop.

### Removed

- Favorites, with F and ⇧F in the popup. Stored favorites are dropped.
- The list of recent clippings in the menu: search instead.
- About Flycut, the choice of menu bar icon, the choice of when to save the history, the switch for pasting from the menu, and Skip text of these lengths.
- ShortcutRecorder and the old preferences window.

## 1.9.7 (2026-08-04)

A release of the original Flycut, [TermiT/Flycut](https://github.com/TermiT/Flycut), before this fork.

First release since 1.9.6 (2020). Focused on crash fixes and modern-macOS
compatibility.

- Fixed a crash on macOS 26 when copying large content from Microsoft Remote
  Desktop Connection (the menu-bar icon update ran off the main thread). (#262, #279)
- Fixed an intermittent crash when a copy was quickly followed by a paste — the
  clipboard store was being modified from a background thread while the UI read
  it. Clipboard capture is now serialized on the main thread.
- Fixed pasting on non-QWERTY keyboard layouts (Russian, Dvorak, and others),
  where the synthesized ⌘V could fail or trigger the wrong action. (#264)
- Fixed a guaranteed crash when lowering the "Save" preference below "After each
  clip" while iCloud Clippings Sync was enabled.
- Fixed the menu search field returning wrong or stale results. (#290)
- Fixed a crash when enabling iCloud sync in unsigned/local builds that lack
  iCloud entitlements; sync now degrades gracefully instead. (#321)
- The project again builds cleanly on current Xcode.

Credits: menu-search fix by @chzhc; several fixes adapted from the
actively-maintained community fork (haad/Flycut) and from contributor pull
requests (#314, #322, #323).
