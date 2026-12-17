<h1><img src="docs/icon.png" width="72" height="72" valign="middle"/> Flycut</h1>

Flycut remembers what you copy, so that you can paste it again. It's a clipboard manager for developers, by Gennadiy Potapov and contributors, based on Jumpcut by Steve Cook.

This is a fork of [TermiT/Flycut](https://github.com/TermiT/Flycut) for macOS 26 and later on Apple silicon. Its version 2 is more than a new look: besides the Liquid Glass design, it revisits what Flycut does, its settings and its wording, to make Flycut simpler:

- a glass popup for pasting, which you can search by typing
- a menu bar menu that searches the history
- a SwiftUI Settings window with fewer settings and clearer wording
- SF Symbols in the menu and a new app icon

The favorites, the iCloud sync, the popup's letter keys and some settings are gone. [CHANGELOG.md](CHANGELOG.md) lists the changes, and [help.md](help.md) explains every setting.

## Use

Copy as always. Flycut keeps the text of each copy in its history: the last 40, unless you choose another number.

**The popup.** Press ⇧⌘V to see the newest clipping in a popup. Keep ⇧⌘ down and press V again for older ones, then let go of the keys to paste the one shown. In the popup:

| Key | What it does |
| --- | --- |
| ↑ ↓ or ← → | Shows the newer or older clipping |
| Home End | Shows the newest or the oldest clipping |
| Return | Pastes the clipping shown |
| Esc | Ends the search, or without a search closes the popup |
| Letters, digits and other characters | Search the history |
| ⌫ | Deletes the last character of the search |

When you type, the popup shows the newest clipping that contains the text, marked in yellow, and counts the clippings that contain it. The arrow keys then go through them, and Esc ends the search, so that they go through all clippings again. From the first character on, the popup stays open when you let go of the keys, until you paste or close it with Esc. You can also scroll in the popup, and double-click it to paste.

<img src="docs/popup-search.png" width="652" alt="The popup searching for http: the first of 3 clippings found, with the match marked in yellow"/>

**The menu.** Click the menu bar icon and type to search the history, then choose a clipping to paste it. The menu also clears the history, combines all clippings into one and opens Settings. To pause Flycut while you copy passwords or other secrets, Option-click the icon. Option-click it again to resume.

<img src="docs/menu-search.png" width="440" alt="The menu searching for http: 3 clippings found, then Clear History…, Combine All into One Clipping, Settings… and Quit Flycut"/>

## Install

1. Download the zip of the latest release from [Releases](https://github.com/videlov/Flycut/releases) and unzip it. With the GitHub CLI: `gh release download -R videlov/Flycut`.
2. Apple hasn't notarized this build, so macOS refuses to open it after a download in a browser. Run `xattr -dr com.apple.quarantine Flycut.app` first.
3. Quit Flycut if it runs, and move Flycut.app to /Applications, replacing the old one.
4. Open Flycut and allow it in System Settings → Privacy & Security → Accessibility. Flycut needs this to paste. If Flycut is listed there from an older version but can't paste, run `tccutil reset Accessibility com.generalarcade.flycut` and allow it again.

Flycut 1 from the GitHub releases shares its settings and history with this version. Flycut 1 from the App Store keeps them in its sandbox, which this version doesn't read.

## Build

You need Xcode 27 or later. Then run:

```
./scripts/build-apple-silicon.sh
```

The app is then in `._build/Release/Flycut.app`. The script signs it with a certificate named "Local Code Signing" if your keychain has one, and ad hoc otherwise. macOS forgets the Accessibility permission of an app signed ad hoc at every build.

[RELEASE_SETUP.md](RELEASE_SETUP.md) describes how a release is made.

## Credits and license

Flycut is by Gennadiy Potapov and contributors ([TermiT/Flycut](https://github.com/TermiT/Flycut)), based on Jumpcut by Steve Cook. The original Flycut is also on the [Mac App Store](https://itunes.apple.com/us/app/flycut-clipboard-manager/id442160987?mt=12) and on the [iOS App Store](https://itunes.apple.com/us/app/flycut/id1273639655?mt=8). This fork changes only the Mac app. To support the original's authors: [paypal.me/flycut](https://paypal.me/flycut).

Flycut is open-source software under the MIT License.
