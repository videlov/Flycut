//
//  SettingsModel.swift
//  Flycut
//
//  Flycut by Gennadiy Potapov and contributors. Based on Jumpcut by Steve Cook.
//
//  This code is open-source software subject to the MIT License; see the homepage
//  at <https://github.com/TermiT/Flycut> for details.
//

import AppKit
import Carbon.HIToolbox
import Combine
import ServiceManagement

/// The app's side of the Settings window: AppController applies a changed setting, such as
/// registering a new hot key or trimming the clipping list, and keeps the old behaviour.
@objc(FCSettingsDelegate)
protocol SettingsDelegate: AnyObject {
    /// The setting stored under this user defaults key has changed.
    func settingsDidChange(_ key: String)
}

/// The user defaults keys Flycut has always used, so that existing settings carry over.
enum SettingsKey {
    static let hotKey = "ShortcutRecorder mainHotkey"
    static let displayNum = "displayNum"
    static let rememberNum = "rememberNum"
    static let favoritesRememberNum = "favoritesRememberNum"
    static let menuIcon = "menuIcon"
    static let menuSelectionPastes = "menuSelectionPastes"
    static let loadOnStartup = "loadOnStartup"
    static let savePreference = "savePreference"
    static let removeDuplicates = "removeDuplicates"
    static let pasteMovesToTop = "pasteMovesToTop"
    static let saveToLocation = "saveToLocation"
    static let autoSaveToLocation = "autoSaveToLocation"
    static let saveForgottenClippings = "saveForgottenClippings"
    static let saveForgottenFavorites = "saveForgottenFavorites"
    static let syncSettingsViaICloud = "syncSettingsViaICloud"
    static let syncClippingsViaICloud = "syncClippingsViaICloud"
    static let stickyBezel = "stickyBezel"
    static let wraparoundBezel = "wraparoundBezel"
    static let displayClippingSource = "displayClippingSource"
    static let bezelAlpha = "bezelAlpha"
    static let bezelWidth = "bezelWidth"
    static let bezelHeight = "bezelHeight"
    static let skipPasswordFields = "skipPasswordFields"
    static let skipPboardTypes = "skipPboardTypes"
    static let skipPboardTypesList = "skipPboardTypesList"
    static let skipPasswordLengths = "skipPasswordLengths"
    static let skipPasswordLengthsList = "skipPasswordLengthsList"
    static let revealPasteboardTypes = "revealPasteboardTypes"
}

/// The state of the Settings window, and the recording of a new shortcut.
@MainActor
final class SettingsModel: ObservableObject {
    weak var delegate: SettingsDelegate?

    @Published private(set) var shortcut: Shortcut = .none
    @Published private(set) var isRecording = false
    /// The modifiers held down while recording.
    @Published private(set) var recordingFlags: NSEvent.ModifierFlags = []
    /// Set for a moment after a key without Command, Option or Control was typed.
    @Published private(set) var isRejected = false
    @Published private(set) var loginItemStatus = SMAppService.mainApp.status

    private var eventMonitor: Any?
    private var hotKeyModeToken: UnsafeMutableRawPointer?
    /// A click ends the recording before the field's button sees it; this keeps that click from
    /// starting the recording again.
    private var stoppedByClick: TimeInterval?

    init() {
        reload()
    }

    func reload() {
        shortcut = Self.storedShortcut()
        loginItemStatus = SMAppService.mainApp.status
    }

    /// Tells the app about a changed setting.
    func changed(_ key: String) {
        delegate?.settingsDidChange(key)
    }

    static func storedShortcut() -> Shortcut {
        guard let stored = UserDefaults.standard.dictionary(forKey: SettingsKey.hotKey),
              let keyCode = (stored["keyCode"] as? NSNumber)?.intValue
        else { return .standard }
        let modifiers = (stored["modifierFlags"] as? NSNumber)?.uintValue ?? 0
        return Shortcut(keyCode: keyCode, modifiers: modifiers)
    }

    func set(_ shortcut: Shortcut) {
        self.shortcut = shortcut
        UserDefaults.standard.set(
            ["keyCode": NSNumber(value: shortcut.keyCode), "modifierFlags": NSNumber(value: shortcut.modifiers)],
            forKey: SettingsKey.hotKey)
        changed(SettingsKey.hotKey)
    }

    // MARK: Open at login

    var opensAtLogin: Bool {
        loginItemStatus == .enabled || loginItemStatus == .requiresApproval
    }

    func setOpensAtLogin(_ enabled: Bool) {
        LoginItem.setEnabled(enabled)
        loginItemStatus = SMAppService.mainApp.status
    }

    // MARK: Recording

    func toggleRecording() {
        if let stopped = stoppedByClick, ProcessInfo.processInfo.systemUptime - stopped < 1 {
            stoppedByClick = nil
            return
        }
        stoppedByClick = nil
        isRecording ? stopRecording() : startRecording()
    }

    func startRecording() {
        stopRecording()
        isRecording = true
        recordingFlags = []
        // Turn off all hot keys while recording, Flycut's own and the system's, so that a
        // shortcut already in use reaches the field (as ShortcutRecorder did).
        hotKeyModeToken = PushSymbolicHotKeyMode(OptionBits(kHIHotKeyModeAllDisabled))

        eventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.keyDown, .flagsChanged, .leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            // local monitors run on the main thread
            let consumed = MainActor.assumeIsolated { self?.consume(event) ?? false }
            return consumed ? nil : event
        }
    }

    func stopRecording() {
        guard isRecording else { return }
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
        }
        eventMonitor = nil
        if let hotKeyModeToken {
            PopSymbolicHotKeyMode(hotKeyModeToken)
        }
        hotKeyModeToken = nil
        isRecording = false
        recordingFlags = []
    }

    /// Handles an event while recording; true if it must not reach the window.
    private func consume(_ event: NSEvent) -> Bool {
        guard isRecording else { return false }

        switch event.type {
        case .flagsChanged:
            recordingFlags = event.modifierFlags.intersection(Shortcut.modifierMask)
            return true

        case .leftMouseDown, .rightMouseDown:
            stoppedByClick = ProcessInfo.processInfo.systemUptime
            stopRecording()
            return false

        case .keyDown:
            let flags = event.modifierFlags.intersection(Shortcut.modifierMask)
            let keyCode = Int(event.keyCode)

            if flags.isEmpty && keyCode == kVK_Escape {
                stopRecording()
            } else if flags.isEmpty && (keyCode == kVK_Delete || keyCode == kVK_ForwardDelete) {
                set(.none)
                stopRecording()
            } else {
                let shortcut = Shortcut(keyCode: keyCode, modifiers: UInt(flags.rawValue))
                if shortcut.isUsable {
                    set(shortcut)
                    stopRecording()
                } else {
                    reject()
                }
            }
            return true

        default:
            return false
        }
    }

    private func reject() {
        NSSound.beep()
        isRejected = true
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.6))
            self?.isRejected = false
        }
    }
}

/// Open at login, as a login item of the app itself (System Settings > General > Login Items).
@objc(FCLoginItem)
final class LoginItem: NSObject {
    @objc static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    @discardableResult
    @objc static func setEnabled(_ enabled: Bool) -> Bool {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("Flycut: could not %@ the login item: %@", enabled ? "add" : "remove", error.localizedDescription)
            return false
        }
        UserDefaults.standard.set(enabled, forKey: SettingsKey.loadOnStartup)
        return true
    }

    /// Flycut 1 stored Open at login as loadOnStartup. The first start of this version registers
    /// the app's own login item if that was on, once. It doesn't check the status first: just after
    /// AppController has removed Flycut 1's entry from the login items list, the status may still
    /// count that entry.
    @objc static func migrateIfNeeded() {
        let migratedKey = "loginItemMigrated"
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: migratedKey) else { return }
        defaults.set(true, forKey: migratedKey)
        if defaults.bool(forKey: SettingsKey.loadOnStartup) {
            setEnabled(true)
        }
    }
}

/// Whether this build of Flycut may use iCloud: only builds signed with General Arcade's
/// provisioning profile, such as the App Store version, have the iCloud container.
@objc(FCICloud)
final class ICloud: NSObject {
    @objc static let isAvailable: Bool = {
        guard let task = SecTaskCreateFromSelf(nil),
              let value = SecTaskCopyValueForEntitlement(
                task, "com.apple.developer.icloud-container-identifiers" as CFString, nil)
        else { return false }
        if let containers = value as? [String] {
            return !containers.isEmpty
        }
        return (value as? String).map { !$0.isEmpty } ?? false
    }()
}

/// Whether Flycut runs in the App Sandbox, where it can't write to folders of its own choice.
enum Sandbox {
    static let isActive = ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil
}
