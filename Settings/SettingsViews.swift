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
        case .clippings: NSLocalizedString("Clippings", comment: "Settings tab")
        case .saving: NSLocalizedString("Saving", comment: "Settings tab")
        case .bezel: NSLocalizedString("Bezel", comment: "Settings tab")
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
        case .general: 490
        case .clippings: 290
        case .saving: 510
        case .bezel: 590
        case .privacy: 540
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
    @AppStorage(SettingsKey.menuIcon) private var menuIcon = 0
    @AppStorage(SettingsKey.menuSelectionPastes) private var menuSelectionPastes = true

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
                        Text("Clipboard history for developers.")
                            .foregroundStyle(.secondary)
                        Text("Version \(version)")
                            .font(.callout)
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.vertical, 6)
            }

            Section {
                LabeledContent("Open the bezel") {
                    ShortcutField()
                }
            } footer: {
                Text("Keep the modifier keys down and press the key again for older clippings. Release the keys to paste.")
                    .formFooter()
            }

            Section {
                Toggle("Open at login", isOn: Binding(
                    get: { model.opensAtLogin },
                    set: { model.setOpensAtLogin($0) }))

                Picker("Menu bar icon", selection: $menuIcon) {
                    ForEach(MenuIcons.Style.allCases, id: \.rawValue) { style in
                        Image(nsImage: MenuIcons.image(for: style))
                            .renderingMode(style == .color ? .original : .template)
                            .accessibilityLabel(Text(style.title))
                            .tag(style.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .fixedSize()
                .onChange(of: menuIcon) { _, _ in model.changed(SettingsKey.menuIcon) }

                Toggle("Paste a clipping chosen in the menu", isOn: $menuSelectionPastes)
            } footer: {
                if model.loginItemStatus == .requiresApproval {
                    Text("Allow Flycut in System Settings > General > Login Items.")
                        .formFooter()
                } else {
                    Text("Option-click the menu bar icon to pause Flycut: it ignores new copies until you Option-click again.")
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
    @AppStorage(SettingsKey.favoritesRememberNum) private var favoritesRememberNum = 40
    @AppStorage(SettingsKey.removeDuplicates) private var removeDuplicates = false
    @AppStorage(SettingsKey.pasteMovesToTop) private var pasteMovesToTop = false

    var body: some View {
        Form {
            Section {
                NumberSetting(title: "Clippings to remember", value: $rememberNum, range: 10...999)
                    .onChange(of: rememberNum) { _, _ in model.changed(SettingsKey.rememberNum) }
                NumberSetting(title: "Clippings in the menu", value: $displayNum, range: 5...min(99, max(rememberNum, 5)))
                    .onChange(of: displayNum) { _, _ in model.changed(SettingsKey.displayNum) }
                NumberSetting(title: "Favorites to remember", value: $favoritesRememberNum, range: 10...999)
                    .onChange(of: favoritesRememberNum) { _, _ in model.changed(SettingsKey.favoritesRememberNum) }
            } footer: {
                Text("F in the bezel shows the favorites, and ⇧F adds a clipping to them.")
                    .formFooter()
            }

            Section {
                Toggle("Remove duplicates", isOn: $removeDuplicates)
                Toggle("Move a pasted clipping to the top", isOn: $pasteMovesToTop)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Saving

private struct SavingPage: View {
    @EnvironmentObject private var model: SettingsModel
    @AppStorage(SettingsKey.savePreference) private var savePreference = 1
    @AppStorage(SettingsKey.saveForgottenClippings) private var saveForgottenClippings = false
    @AppStorage(SettingsKey.saveForgottenFavorites) private var saveForgottenFavorites = true
    @AppStorage(SettingsKey.syncSettingsViaICloud) private var syncSettings = false
    @AppStorage(SettingsKey.syncClippingsViaICloud) private var syncClippings = false

    var body: some View {
        Form {
            Section {
                Picker("Keep the history", selection: $savePreference) {
                    Text("Until Flycut quits").tag(0)
                    Text("Save when Flycut quits").tag(1)
                    Text("Save after each copy").tag(2)
                }
                .onChange(of: savePreference) { _, _ in model.changed(SettingsKey.savePreference) }
            } footer: {
                Text("A saved history is there again after a restart.")
                    .formFooter()
            }

            Section {
                FolderSetting(title: "Save from the bezel to", key: SettingsKey.saveToLocation)
                Toggle("Save forgotten clippings", isOn: $saveForgottenClippings)
                Toggle("Save forgotten favorites", isOn: $saveForgottenFavorites)
                FolderSetting(title: "Save forgotten items to", key: SettingsKey.autoSaveToLocation)
                    .disabled(!saveForgottenClippings && !saveForgottenFavorites)
            } header: {
                Text("Text Files")
            } footer: {
                Text("S in the bezel saves the clipping as a text file. Clippings that drop off the end of the history can be saved too, in a folder per month.")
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

                LabeledContent("Glass") {
                    Slider(value: $darkness, in: 0.1...0.9) {
                        Text("Glass")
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

                Toggle("Show the source app and time", isOn: $showsSource)
                    .onChange(of: showsSource) { _, _ in model.changed(SettingsKey.displayClippingSource) }
            }

            Section {
                Toggle("Keep the bezel open when the keys are released", isOn: $sticky)
                Toggle("Wrap around at the ends of the list", isOn: $wrapsAround)
                LabeledContent("Keys in the bezel") {
                    KeysButton()
                }
            } footer: {
                Text("An open bezel pastes with Return and closes with Esc.")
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

/// Shows what each key does in the bezel.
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
        .help(Text("Keys in the bezel"))
        .accessibilityLabel(Text("Keys in the bezel"))
        .popover(isPresented: $isShown, arrowEdge: .trailing) {
            KeyReference()
                .padding(18)
        }
    }
}

/// What each key does while the bezel is open.
private struct KeyReference: View {
    private let keys: [(String, LocalizedStringKey)] = [
        ("↑ ↓  J K", "Newer or older clipping"),
        ("1 … 9, 0", "Go to clipping 1 to 10"),
        ("Home  End", "First or last clipping"),
        ("↩", "Paste"),
        ("⌫", "Delete the clipping"),
        ("S  ⇧S", "Save as a text file, and delete"),
        ("F  ⇧F", "Show the favorites, add to them"),
        ("Esc", "Close"),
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
    @AppStorage(SettingsKey.skipPasswordLengths) private var skipsLengths = false
    @AppStorage(SettingsKey.skipPasswordLengthsList) private var lengths = "12, 20, 32"
    @AppStorage(SettingsKey.revealPasteboardTypes) private var revealsTypes = false

    var body: some View {
        Form {
            Section {
                Toggle("Skip passwords", isOn: $skipsPasswords)
            } footer: {
                Text("Flycut leaves out what password managers mark as private, and text that looks like a password.")
                    .formFooter()
            }

            Section {
                Toggle("Skip these pasteboard types", isOn: $skipsTypes)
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
                Text("Separated by commas. Password managers mark a copied password with a type such as org.nspasteboard.ConcealedType.")
                    .formFooter()
            }
            .disabled(!skipsPasswords)

            Section {
                Toggle("Skip text of these lengths", isOn: $skipsLengths)
                TextField("Lengths", text: $lengths)
                    .labelsHidden()
                    .font(.callout.monospaced())
                    .disabled(!skipsLengths)
            } footer: {
                Text("Only text with upper- and lowercase letters and digits, and no spaces, as a generated password has.")
                    .formFooter()
            }
            .disabled(!skipsPasswords)

            Section {
                Toggle("Add the types of each copy to the history", isOn: $revealsTypes)
            } footer: {
                Text("Shows the types an app gives a copy, so that you can add a password type above. Turn it off again afterwards.")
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
