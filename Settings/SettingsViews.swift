//
//  SettingsViews.swift
//  Flycut
//
//  Flycut by Gennadiy Potapov and contributors. Based on Jumpcut by Steve Cook.
//
//  This code is open-source software subject to the MIT License; see the homepage
//  at <https://github.com/TermiT/Flycut> for details.
//

import AppKit
import SwiftUI

// The pages of the Settings window. Each setting reads and writes the user defaults key that
// Flycut has always used, so existing settings carry over.

enum SettingsPage: String, CaseIterable {
    case general, clippings, saving, bezel, privacy

    static let width: CGFloat = 540

    var title: String {
        switch self {
        case .general: NSLocalizedString("General", comment: "Settings tab")
        case .clippings: NSLocalizedString("History", comment: "Settings tab")
        case .saving: NSLocalizedString("Saving", comment: "Settings tab")
        case .bezel: NSLocalizedString("Popup", comment: "Settings tab")
        case .privacy: NSLocalizedString("Privacy", comment: "Settings tab")
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .clippings: "list.clipboard"
        case .saving: "square.and.arrow.down"
        case .bezel: "rectangle.stack"
        case .privacy: "hand.raised"
        }
    }

    var height: CGFloat {
        switch self {
        case .general: 411
        case .clippings: 336
        case .saving: 435
        case .bezel: 590
        case .privacy: 412
        }
    }

    @MainActor @ViewBuilder
    var content: some View {
        switch self {
        case .general: GeneralPage()
        case .clippings: ClippingsPage()
        case .saving: SavingPage()
        case .bezel: BezelPage()
        case .privacy: PrivacyPage()
        }
    }
}

// MARK: - General

private struct GeneralPage: View {
    @EnvironmentObject private var model: SettingsModel

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: "Flycut")
                            .font(.title2.weight(.semibold))
                        Text("Remembers what you copy, so that you can paste it again.")
                            .foregroundStyle(.secondary)
                        Text("Version \(version)")
                            .font(.callout)
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.vertical, 6)
            }

            Section {
                LabeledContent("Paste from the history") {
                    ShortcutField()
                }
            } footer: {
                Text("The shortcut shows the newest clipping in a popup. Keep the modifier keys down and press the key again for older ones. Let go of the keys to paste the one shown.")
                    .formFooter()
            }

            Section {
                Toggle("Open at login", isOn: Binding(
                    get: { model.opensAtLogin },
                    set: { model.setOpensAtLogin($0) }))
            } footer: {
                if model.loginItemStatus == .requiresApproval {
                    Text("Allow Flycut in System Settings > General > Login Items.")
                        .formFooter()
                } else {
                    Text("To pause Flycut, Option-click its menu bar icon. It then ignores what you copy until you Option-click the icon again.")
                        .formFooter()
                }
            }

            Section {
                HStack {
                    Link(destination: URL(string: "https://github.com/videlov/Flycut")!) {
                        Label("Flycut on GitHub", systemImage: "arrow.up.forward.square")
                    }
                    Spacer()
                    Button("Quit Flycut") {
                        NSApp.terminate(nil)
                    }
                    .buttonStyle(.glass)
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// The shortcut in a glass capsule: click it to record a new one.
private struct ShortcutField: View {
    @EnvironmentObject private var model: SettingsModel

    private var shortcut: Shortcut { model.shortcut }

    var body: some View {
        HStack(spacing: 6) {
            Button {
                model.toggleRecording()
            } label: {
                Text(title)
                    .font(isShowingShortcut ? .system(.body, design: .rounded).weight(.medium) : .callout)
                    .foregroundStyle(titleStyle)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Shortcut"))
            .accessibilityValue(Text(shortcut.isEmpty ? "" : shortcut.displayString))

            if model.isRecording {
                Image(systemName: "record.circle")
                    .foregroundStyle(.red)
                    .symbolEffect(.pulse)
            } else if !shortcut.isEmpty {
                Button {
                    model.set(.none)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help("Remove shortcut")
            }
        }
        .frame(width: 128)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .glassEffect(glass, in: .capsule)
        .animation(.snappy(duration: 0.2), value: model.isRecording)
    }

    private var isShowingShortcut: Bool {
        !model.isRecording && !model.isRejected && !shortcut.isEmpty
    }

    private var title: String {
        if model.isRejected {
            return NSLocalizedString("Add ⌘, ⌥ or ⌃", comment: "A shortcut needs one of these modifiers")
        }
        if model.isRecording {
            return model.recordingFlags.isEmpty
                ? NSLocalizedString("Type shortcut", comment: "")
                : Keyboard.symbols(for: model.recordingFlags)
        }
        return shortcut.isEmpty ? NSLocalizedString("Record shortcut", comment: "") : shortcut.displayString
    }

    private var titleStyle: AnyShapeStyle {
        if model.isRejected { return AnyShapeStyle(.orange) }
        if model.isRecording { return AnyShapeStyle(.tint) }
        return shortcut.isEmpty ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary)
    }

    private var glass: Glass {
        model.isRecording ? .regular.tint(.accentColor.opacity(0.35)).interactive() : .regular.interactive()
    }
}

// MARK: - Clippings

private struct ClippingsPage: View {
    @EnvironmentObject private var model: SettingsModel
    @AppStorage(SettingsKey.rememberNum) private var rememberNum = 40
    @AppStorage(SettingsKey.displayNum) private var displayNum = 10
    @AppStorage(SettingsKey.removeDuplicates) private var removeDuplicates = false
    @AppStorage(SettingsKey.pasteMovesToTop) private var pasteMovesToTop = false

    var body: some View {
        Form {
            Section {
                NumberSetting(title: "Clippings to keep", value: $rememberNum, range: 10...999)
                    .onChange(of: rememberNum) { _, _ in model.changed(SettingsKey.rememberNum) }
                NumberSetting(title: "Search results in the menu", value: $displayNum, range: 5...min(99, max(rememberNum, 5)))
                    .onChange(of: displayNum) { _, _ in model.changed(SettingsKey.displayNum) }
            } footer: {
                Text("When the history is full, each new copy pushes out the oldest clipping. To search the history, click the menu bar icon and type.")
                    .formFooter()
            }

            Section {
                Toggle("Remove duplicates", isOn: $removeDuplicates)
            } footer: {
                Text("Copying text that is already in the history moves it to the top instead of adding it twice.")
                    .formFooter()
            }

            Section {
                Toggle("Move a clipping to the top when you paste it", isOn: $pasteMovesToTop)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Saving

private struct SavingPage: View {
    @EnvironmentObject private var model: SettingsModel
    @AppStorage(SettingsKey.saveForgottenClippings) private var saveForgottenClippings = false
    @AppStorage(SettingsKey.syncSettingsViaICloud) private var syncSettings = false
    @AppStorage(SettingsKey.syncClippingsViaICloud) private var syncClippings = false

    var body: some View {
        Form {
            Section {
                FolderSetting(title: "Save clippings to", key: SettingsKey.saveToLocation)
            } header: {
                Text("Text files")
            } footer: {
                Text("Press S in the popup to save the clipping it shows as a text file.")
                    .formFooter()
            }

            Section {
                Toggle("Save clippings that drop out of the history", isOn: $saveForgottenClippings)
                FolderSetting(title: "Save them to", key: SettingsKey.autoSaveToLocation)
                    .disabled(!saveForgottenClippings)
            } footer: {
                Text("When the history is full, Flycut saves the oldest clipping as a text file before it drops out, in a folder for each month.")
                    .formFooter()
            }

            Section {
                Toggle("Sync settings", isOn: ICloud.isAvailable ? $syncSettings : .constant(false))
                    .onChange(of: syncSettings) { _, _ in model.changed(SettingsKey.syncSettingsViaICloud) }
                Toggle("Sync clippings", isOn: ICloud.isAvailable ? $syncClippings : .constant(false))
                    .onChange(of: syncClippings) { _, _ in model.changed(SettingsKey.syncClippingsViaICloud) }
            } header: {
                Text("iCloud")
            } footer: {
                if !ICloud.isAvailable {
                    Text("This copy of Flycut can't use iCloud. iCloud sync needs the App Store version.")
                        .formFooter()
                }
            }
            .disabled(!ICloud.isAvailable)
        }
        .formStyle(.grouped)
    }
}

/// A folder from the user defaults, with a button to choose another.
private struct FolderSetting: View {
    let title: LocalizedStringKey
    let key: String
    @State private var url: URL?

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 8) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: (url ?? Self.desktop).path))
                    .resizable()
                    .frame(width: 16, height: 16)
                Text(verbatim: FileManager.default.displayName(atPath: (url ?? Self.desktop).path))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help((url ?? Self.desktop).path)
                Button("Choose…", action: choose)
                    .buttonStyle(.glass)
            }
        }
        .onAppear { url = UserDefaults.standard.url(forKey: key) }
        .disabled(Sandbox.isActive)
    }

    /// Where Flycut saves when no folder is set.
    private static let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
        ?? URL(fileURLWithPath: NSHomeDirectory())

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = url ?? Self.desktop
        panel.prompt = NSLocalizedString("Choose", comment: "Open panel button")
        guard panel.runModal() == .OK, let chosen = panel.url else { return }
        UserDefaults.standard.set(chosen, forKey: key)
        url = chosen
    }
}

// MARK: - Bezel

private struct BezelPage: View {
    @EnvironmentObject private var model: SettingsModel
    @AppStorage(SettingsKey.bezelAlpha) private var darkness = 0.25
    @AppStorage(SettingsKey.bezelWidth) private var width = 500.0
    @AppStorage(SettingsKey.bezelHeight) private var height = 320.0
    @AppStorage(SettingsKey.displayClippingSource) private var showsSource = true
    @AppStorage(SettingsKey.stickyBezel) private var sticky = false
    @AppStorage(SettingsKey.wraparoundBezel) private var wrapsAround = false

    private var screenSize: CGSize {
        NSScreen.main?.visibleFrame.size ?? CGSize(width: 1440, height: 900)
    }

    var body: some View {
        Form {
            Section {
                BezelPreview(darkness: darkness, showsSource: showsSource,
                             aspectRatio: max(width, 1) / max(height, 1))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)

                LabeledContent("Background") {
                    Slider(value: $darkness, in: 0.1...0.9) {
                        Text("Background")
                    } minimumValueLabel: {
                        Text("Lighter")
                    } maximumValueLabel: {
                        Text("Darker")
                    }
                    .labelsHidden()
                    .frame(width: 280)
                }
                .onChange(of: darkness) { _, _ in model.changed(SettingsKey.bezelAlpha) }

                SizeSetting(title: "Width", value: $width, range: 200...max(screenSize.width, 200))
                    .onChange(of: width) { _, _ in model.changed(SettingsKey.bezelWidth) }
                SizeSetting(title: "Height", value: $height, range: 200...max(screenSize.height, 200))
                    .onChange(of: height) { _, _ in model.changed(SettingsKey.bezelHeight) }

                Toggle("Show where and when it was copied", isOn: $showsSource)
                    .onChange(of: showsSource) { _, _ in model.changed(SettingsKey.displayClippingSource) }
            }

            Section {
                Toggle("Stay open when you let go of the keys", isOn: $sticky)
                Toggle("After the oldest clipping, start again at the newest", isOn: $wrapsAround)
                LabeledContent("Keys in the popup") {
                    KeysButton()
                }
            } footer: {
                Text("In the popup, Return pastes the clipping shown and Esc closes the popup.")
                    .formFooter()
            }
        }
        .formStyle(.grouped)
    }
}

/// The bezel with a sample clipping, over a colourful background so that the glass shows.
private struct BezelPreview: View {
    let darkness: Double
    let showsSource: Bool
    let aspectRatio: CGFloat

    @StateObject private var sample: BezelModel = {
        let model = BezelModel()
        model.text = "func greet(_ name: String) -> String {\n    \"Hello, \\(name)!\"\n}"
        model.position = String(format: NSLocalizedString("%d of %d", comment: "Position in the bezel"), 3, 40)
        let terminal = "/System/Applications/Utilities/Terminal.app"
        model.source = FileManager.default.displayName(atPath: terminal).replacingOccurrences(of: ".app", with: "")
        model.icon = NSWorkspace.shared.icon(forFile: terminal)
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.doesRelativeDateFormatting = true
        model.date = formatter.string(from: .now)
        return model
    }()

    var body: some View {
        let maxSize = CGSize(width: 340, height: 190)
        let size = aspectRatio > maxSize.width / maxSize.height
            ? CGSize(width: maxSize.width, height: maxSize.width / aspectRatio)
            : CGSize(width: maxSize.height * aspectRatio, height: maxSize.height)

        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.98, green: 0.55, blue: 0.35),
                                              Color(red: 0.55, green: 0.35, blue: 0.85),
                                              Color(red: 0.2, green: 0.55, blue: 0.95)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            BezelView(model: sample)
                .frame(width: max(size.width, 150), height: max(size.height, 120))
                .allowsHitTesting(false)
        }
        .frame(height: maxSize.height + 36)
        .onAppear(perform: update)
        .onChange(of: darkness) { _, _ in update() }
        .onChange(of: showsSource) { _, _ in update() }
        .accessibilityHidden(true)
    }

    private func update() {
        sample.darkness = darkness
        sample.showsSource = showsSource
    }
}

/// Shows what each key does in the popup.
private struct KeysButton: View {
    @State private var isShown = false

    var body: some View {
        Button {
            isShown.toggle()
        } label: {
            Image(systemName: "info.circle")
                .font(.title3)
        }
        .buttonStyle(.borderless)
        .help(Text("Keys in the popup"))
        .accessibilityLabel(Text("Keys in the popup"))
        .popover(isPresented: $isShown, arrowEdge: .trailing) {
            KeyReference()
                .padding(18)
        }
    }
}

/// What each key does while the popup is open.
private struct KeyReference: View {
    private let keys: [(String, LocalizedStringKey)] = [
        ("↑ ↓  J K", "Newer or older clipping"),
        ("1 … 9, 0", "Clipping 1 to 10"),
        ("Home  End", "Newest or oldest clipping"),
        ("↩", "Paste it"),
        ("⌫", "Remove it from the history"),
        ("S", "Save it as a text file"),
        ("⇧S", "Save it as a text file, then remove it"),
        ("Esc", "Close the popup"),
    ]

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
            ForEach(keys.indices, id: \.self) { index in
                GridRow {
                    Text(verbatim: keys[index].0)
                        .font(.system(.callout, design: .rounded).weight(.medium))
                        .foregroundStyle(.secondary)
                        .gridColumnAlignment(.trailing)
                    Text(keys[index].1)
                        .font(.callout)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

/// A size in points with a slider.
private struct SizeSetting: View {
    let title: LocalizedStringKey
    @Binding var value: Double
    let range: ClosedRange<Double>

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 10) {
                Slider(value: Binding(get: { value }, set: { value = $0.rounded() }), in: range)
                    .labelsHidden()
                    .frame(width: 210)
                Text(verbatim: "\(Int(value.rounded())) pt")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 58, alignment: .trailing)
            }
        }
    }
}

// MARK: - Privacy

private struct PrivacyPage: View {
    @AppStorage(SettingsKey.skipPasswordFields) private var skipsPasswords = true
    @AppStorage(SettingsKey.skipPboardTypes) private var skipsTypes = true
    @AppStorage(SettingsKey.skipPboardTypesList) private var types = ""
    /// The types as shown: with a space after each comma, which Flycut ignores.
    @State private var typesText = ""
    @AppStorage(SettingsKey.revealPasteboardTypes) private var revealsTypes = false

    var body: some View {
        Form {
            Section {
                Toggle("Leave out passwords", isOn: $skipsPasswords)
            } footer: {
                Text("Flycut doesn't keep what a password manager marks as private when you copy a password.")
                    .formFooter()
            }

            Section {
                Toggle("Leave out copies of these types", isOn: $skipsTypes)
                TextField("Types", text: $typesText, axis: .vertical)
                    .labelsHidden()
                    .lineLimit(2...5)
                    .font(.callout.monospaced())
                    .disabled(!skipsTypes)
                    .onAppear { typesText = Self.spaced(types) }
                    .onChange(of: typesText) { _, newValue in
                        if Self.spaced(types) != newValue { types = newValue }
                    }
            } footer: {
                Text("Apps label each copy with types. Password managers use types such as org.nspasteboard.ConcealedType. Separate the types with commas.")
                    .formFooter()
            }
            .disabled(!skipsPasswords)

            Section {
                Toggle("Show the type of each copy in the history", isOn: $revealsTypes)
            } footer: {
                Text("To find out which type an app uses, turn this on, copy something in that app and look at the history: the type is added as a clipping of its own. Turn it off when you are done.")
                    .formFooter()
            }
            .disabled(!skipsPasswords)
        }
        .formStyle(.grouped)
    }
}

private extension PrivacyPage {
    /// "a,b" as "a, b".
    static func spaced(_ list: String) -> String {
        list.split(separator: ",", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .joined(separator: ", ")
    }
}

// MARK: - Shared controls

/// A whole number with a text field and a stepper.
private struct NumberSetting: View {
    let title: LocalizedStringKey
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 6) {
                TextField(title, value: $value, format: .number.grouping(.never))
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .frame(width: 56)
                Stepper(title, value: $value, in: range)
                    .labelsHidden()
            }
        }
        .onChange(of: value) { _, newValue in
            value = min(max(newValue, range.lowerBound), range.upperBound)
        }
    }
}

private extension Text {
    /// The look of an explanation under a section.
    func formFooter() -> some View {
        font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
