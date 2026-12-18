# Flycut Help

This help is for Flycut 2, the Liquid Glass version of Flycut for macOS 26 and later.

## Basics

Copy as always. Flycut keeps the text of each copy in its history, newest first, and you paste from the history with the popup or the menu bar menu. Paste with ⌘V as always to paste what you copied last.

Flycut needs the Accessibility permission to paste: allow it in System Settings → Privacy & Security → Accessibility.

## The popup

Press the shortcut, ⇧⌘V unless you chose another one, to see the newest clipping in a popup. Keep the modifier keys (⇧⌘) down and press the shortcut's key (V) again for older clippings. Let go of the keys to paste the clipping shown.

The popup shows the clipping's text, the app it was copied in and when, and where it is in the history, such as "3 of 40".

<img src="docs/popup.png" width="652" alt="The popup with the newest clipping, copied in Xcode, 1 of 12"/>

| Key | What it does |
| --- | --- |
| The shortcut's key, with the modifier keys | Shows the next older clipping |
| ↑ ↓ or ← → | Shows the newer or older clipping |
| Home End | Shows the newest or the oldest clipping |
| Return or Enter | Pastes the clipping shown and closes the popup |
| Esc | Ends the search, or without a search closes the popup |
| Letters, digits and other characters | Search the history |
| ⌫ | Deletes the last character of the search |

You can also scroll in the popup to go through the clippings, and double-click it to paste the one shown.

### Searching

Type while the popup is open. A search field shows what you typed, and the popup shows the newest clipping that contains it, whatever the case. The text found is marked in yellow, and in a long clipping the popup starts a few lines before it. The counter counts the clippings found, such as "1 of 4". The arrow keys go through them, Home and End show the newest and the oldest one, and Return pastes the one shown. If no clipping contains the text, the popup says "No clippings found".

<img src="docs/popup-search.png" width="652" alt="The popup searching for http: the first of 3 clippings found, with the match marked in yellow"/>

Esc ends the search and keeps the popup open: the search field goes away, and the arrow keys go through all clippings again, starting at the one shown. Press Esc again to close the popup. The search also ends when the popup closes.

From the first character you type, the popup stays open when you let go of the keys, until you paste, close it with Esc or click elsewhere.

## The menu

Click the menu bar icon to open the menu, and type to search the history. The clippings that contain the text show under the search field, the newest first. Choose one to paste it.

<img src="docs/menu-search.png" width="440" alt="The menu searching for http: 3 clippings found, then Clear History…, Combine All into One Clipping, Settings… and Quit Flycut"/>

The menu also has:

- **Clear History…** removes every clipping, after you confirm.
- **Combine All into One Clipping** adds a clipping with the text of all the others, the oldest first, separated by line breaks.
- **Settings…** opens the Settings window.
- **Quit Flycut**

To pause Flycut, Option-click its menu bar icon. The icon is then crossed out, and Flycut ignores what you copy until you Option-click the icon again. Do this before you copy passwords or other secrets that a password manager doesn't mark as private.

## Settings

Choose Settings… in the menu, or open Flycut again, for example in the Finder. The window closes when you switch to another app.

### General

<img src="docs/settings-general.png" width="652" alt="Settings, General: the shortcut ⇧⌘V, Open at login, Show in menu bar and Quit Flycut"/>

- **Paste from the history:** the shortcut that opens the popup. Click it and press the new keys. Esc keeps the old shortcut, and ⌫ removes it.
- **Open at login:** starts Flycut when you log in. If it doesn't, allow Flycut in System Settings → General → Login Items.
- **Show in menu bar:** shows Flycut's icon in the menu bar, for the menu and for pausing Flycut. While the icon is hidden, the shortcut still opens the popup, and opening Flycut again, for example in the Finder, shows Settings. Hiding the icon resumes Flycut if it was paused.
- **Quit Flycut**

### History

<img src="docs/settings-history.png" width="652" alt="Settings, History: 40 clippings to keep, 10 search results in the menu, Remove duplicates and Move a clipping to the top when you paste it"/>

- **Clippings to keep:** 10 to 999, 40 at first. When the history is full, each new copy pushes out the oldest clipping.
- **Search results in the menu:** how many clippings the menu shows for a search, 5 to 99.
- **Remove duplicates:** copying text that is already in the history moves it to the top instead of adding it twice.
- **Move a clipping to the top when you paste it:** a clipping pasted from the popup or the menu becomes the newest.

Flycut saves the history after each copy, so it survives a restart.

### Saving

<img src="docs/settings-saving.png" width="652" alt="Settings, Saving: Save clippings that drop out of the history, to the Desktop"/>

- **Save clippings that drop out of the history:** when the history is full, Flycut saves the oldest clipping as a text file before it drops out. When you clear the history, it saves each clipping this way.
- **Save them to:** the folder for these files, the Desktop at first. Flycut makes a folder in it for each month, such as `Autosave Clippings 2026/12`.

### Popup

A preview shows the popup with a sample clipping as you change these settings.

<img src="docs/settings-popup.png" width="652" alt="Settings, Popup: the preview, Background, Width, Height and the switches below them"/>

- **Background:** from lighter to darker.
- **Width** and **Height** of the popup.
- **Show where and when it was copied:** the app and the time above the clipping.
- **Stay open when you let go of the keys:** the popup then stays open until you press Return or Esc, as it does when you search.
- **After the oldest clipping, start again at the newest:** ↓ after the oldest clipping goes to the newest, and ↑ after the newest to the oldest.

### Privacy

<img src="docs/settings-privacy.png" width="652" alt="Settings, Privacy: Leave out passwords and Leave out copies of these types, with the list of types"/>

- **Leave out passwords:** Flycut doesn't keep what a password manager marks as private when you copy a password.
- **Leave out copies of these types:** apps label each copy with types. Password managers use types such as `org.nspasteboard.ConcealedType`. Separate the types with commas.

## When something doesn't work

- **Flycut doesn't paste:** allow it in System Settings → Privacy & Security → Accessibility. If it's allowed but still can't paste, for example after an update, run `tccutil reset Accessibility com.generalarcade.flycut` in Terminal and allow it again.
- **macOS says Flycut can't be opened:** Apple hasn't notarized this build. Run `xattr -dr com.apple.quarantine /Applications/Flycut.app` in Terminal.
- **The menu bar icon is missing:** Show in menu bar may be off. Open Flycut again, for example in the Finder, and turn it on in Settings → General.
- **The shortcut does nothing:** another app may use the same keys. Choose another shortcut in Settings → General.
- **Something you copied is missing:** Flycut may be paused (the menu bar icon is crossed out), or the copy was a password or of a type left out in Settings → Privacy.
