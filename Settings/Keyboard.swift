//
//  Keyboard.swift
//  Flycut
//
//  Flycut by Gennadiy Potapov and contributors. Based on Jumpcut by Steve Cook.
//
//  This code is open-source software subject to the MIT License; see the homepage
//  at <https://github.com/TermiT/Flycut> for details.
//

import AppKit
import Carbon.HIToolbox

/// A keyboard shortcut as Flycut stores it in the user defaults: the dictionary
/// "ShortcutRecorder mainHotkey" holds the virtual key code ("keyCode") and the Cocoa modifier
/// flags ("modifierFlags"), as ShortcutRecorder wrote them.
struct Shortcut: Equatable {
    static let modifierMask: NSEvent.ModifierFlags = [.control, .option, .shift, .command]
    static let none = Shortcut(keyCode: -1, modifiers: 0)
    /// ⇧⌘V, Flycut's default.
    static let standard = Shortcut(keyCode: kVK_ANSI_V, modifiers: UInt(NSEvent.ModifierFlags([.shift, .command]).rawValue))

    var keyCode: Int
    var modifiers: UInt

    var isEmpty: Bool { keyCode < 0 }

    /// Control, Option, Shift and Command only.
    var flags: NSEvent.ModifierFlags {
        NSEvent.ModifierFlags(rawValue: modifiers).intersection(Self.modifierMask)
    }

    /// A global shortcut needs Command, Option or Control, unless it is a function key.
    var isUsable: Bool {
        !isEmpty && (!flags.isDisjoint(with: [.command, .option, .control]) || Keyboard.isFunctionKey(keyCode))
    }

    /// For example ⇧⌘V.
    var displayString: String {
        Keyboard.symbols(for: flags) + Keyboard.displayName(forKeyCode: keyCode)
    }
}

/// Names for virtual key codes, in the current keyboard layout.
@objc(FCKeyboard)
final class Keyboard: NSObject {

    private static let functionKeys: [Int: String] = [
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
        kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
        kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15", kVK_F16: "F16", kVK_F17: "F17",
        kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",
    ]

    /// Keys without a character of their own.
    private static let specialKeys: [Int: String] = [
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
        kVK_ForwardDelete: "⌦", kVK_Help: "?⃝", kVK_ANSI_KeypadClear: "⌧", kVK_Delete: "⌫",
        kVK_Return: "↩", kVK_ANSI_KeypadEnter: "⌅", kVK_Tab: "⇥", kVK_Escape: "⎋",
    ]

    private static let keypadKeys: Set<Int> = [
        kVK_ANSI_Keypad0, kVK_ANSI_Keypad1, kVK_ANSI_Keypad2, kVK_ANSI_Keypad3, kVK_ANSI_Keypad4,
        kVK_ANSI_Keypad5, kVK_ANSI_Keypad6, kVK_ANSI_Keypad7, kVK_ANSI_Keypad8, kVK_ANSI_Keypad9,
        kVK_ANSI_KeypadDecimal, kVK_ANSI_KeypadMultiply, kVK_ANSI_KeypadPlus, kVK_ANSI_KeypadDivide,
        kVK_ANSI_KeypadMinus, kVK_ANSI_KeypadEquals,
    ]

    static func isFunctionKey(_ keyCode: Int) -> Bool {
        functionKeys[keyCode] != nil
    }

    /// ⌃⌥⇧⌘, in the order macOS shows them.
    static func symbols(for flags: NSEvent.ModifierFlags) -> String {
        var result = ""
        if flags.contains(.control) { result += "⌃" }
        if flags.contains(.option) { result += "⌥" }
        if flags.contains(.shift) { result += "⇧" }
        if flags.contains(.command) { result += "⌘" }
        return result
    }

    /// The key as the shortcut field shows it: V, F5, Space, ←.
    static func displayName(forKeyCode keyCode: Int) -> String {
        if let name = functionKeys[keyCode] ?? specialKeys[keyCode] {
            return name
        }
        if keyCode == kVK_Space {
            return NSLocalizedString("Space", comment: "The space bar in a keyboard shortcut")
        }
        let name = character(forKeyCode: keyCode)?.uppercased() ?? "#\(keyCode)"
        if keypadKeys.contains(keyCode) {
            return String(format: NSLocalizedString("Keypad %@", comment: "A key on the numeric keypad"), name)
        }
        return name
    }

    /// Cocoa modifier flags as the Carbon hot key API wants them.
    @objc static func carbonModifiers(fromCocoa cocoa: UInt) -> UInt32 {
        let flags = NSEvent.ModifierFlags(rawValue: cocoa)
        var carbon = 0
        if flags.contains(.command) { carbon |= cmdKey }
        if flags.contains(.option) { carbon |= optionKey }
        if flags.contains(.control) { carbon |= controlKey }
        if flags.contains(.shift) { carbon |= shiftKey }
        return UInt32(carbon)
    }

    /// What the key types without modifiers in the current keyboard layout. A layout that cannot
    /// type ASCII, such as Bulgarian or Japanese, is replaced by its ASCII-capable layout, as
    /// macOS does for shortcuts.
    private static func character(forKeyCode keyCode: Int) -> String? {
        guard keyCode >= 0, keyCode <= Int(UInt16.max),
              let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }

        let layoutData = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        var deadKeyState: UInt32 = 0
        var characters = [UniChar](repeating: 0, count: 4)
        var length = 0
        let status = layoutData.withUnsafeBytes { buffer -> OSStatus in
            guard let layout = buffer.bindMemory(to: UCKeyboardLayout.self).baseAddress else {
                return OSStatus(paramErr)
            }
            return UCKeyTranslate(layout, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0,
                                  UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask),
                                  &deadKeyState, characters.count, &length, &characters)
        }
        guard status == noErr, length > 0 else { return nil }

        let string = String(utf16CodeUnits: characters, count: length)
        return string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : string
    }
}
