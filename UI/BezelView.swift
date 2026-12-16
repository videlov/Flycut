//
//  BezelView.swift
//  Flycut
//
//  Flycut by Gennadiy Potapov and contributors. Based on Jumpcut by Steve Cook.
//
//  This code is open-source software subject to the MIT License; see the homepage
//  at <https://github.com/TermiT/Flycut> for details.
//

import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// What the bezel shows: one clipping, where it is in the list, and where it came from.
final class BezelModel: ObservableObject {
    @Published var text = ""
    /// "3 of 40", or "Empty".
    @Published var position = ""
    @Published var source = ""
    @Published var date = ""
    @Published var icon: NSImage?
    /// The "bezelAlpha" setting, from 0.1 (light glass) to 0.9 (nearly opaque).
    @Published var darkness = 0.25
    @Published var showsSource = true
    /// What was typed after F to search the history, or nil while the bezel shows no search field.
    @Published var search: String?
}

/// The content of BezelWindow, the panel that the Flycut shortcut opens: Liquid Glass with the
/// clipping on a darker card. AppController sets it through BezelWindow.
@objc(FCBezelContent)
final class BezelContent: NSObject {
    /// The room around the bezel for its shadow: the window is this much larger on each side.
    @objc static let margin: CGFloat = 36

    private let model = BezelModel()
    @objc let view: NSView

    override init() {
        let host = BezelHostingView(rootView: BezelView(model: model, margin: Self.margin))
        // the window decides the size; the view fills it
        host.sizingOptions = []
        view = host
        super.init()
    }

    @objc var text: String {
        get { model.text }
        set { model.text = newValue }
    }

    @objc var position: String {
        get { model.position }
        set { model.position = newValue }
    }

    @objc var source: String {
        get { model.source }
        set { model.source = newValue }
    }

    @objc var date: String {
        get { model.date }
        set { model.date = newValue }
    }

    @objc var icon: NSImage? {
        get { model.icon }
        set { model.icon = newValue }
    }

    @objc var darkness: Double {
        get { model.darkness }
        set { model.darkness = newValue }
    }

    @objc var showsSource: Bool {
        get { model.showsSource }
        set { model.showsSource = newValue }
    }

    @objc var search: String? {
        get { model.search }
        set { model.search = newValue }
    }
}

/// Leaves the keyboard to the window, which passes every key to AppController.
private final class BezelHostingView: NSHostingView<BezelView> {
    override var acceptsFirstResponder: Bool { false }
}

struct BezelView: View {
    @ObservedObject var model: BezelModel
    /// Room around the glass for its shadow.
    var margin: CGFloat = 0

    private static let cornerRadius: CGFloat = 26
    private static let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

    var body: some View {
        VStack(spacing: 12) {
            if let search = model.search {
                SearchField(text: search)
            }
            if showsHeader {
                header
            }
            clipping
            footer
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassEffect(.regular.tint(tint), in: Self.shape)
        .background { OuterShadow(shape: Self.shape) }
        .padding(margin)
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .combine)
    }

    /// Always the same height, so that the clipping starts at the same place for every clipping,
    /// with or without an app icon, and while a search finds none.
    private var showsHeader: Bool {
        model.showsSource
    }

    /// Darker with a higher "bezelAlpha".
    private var tint: Color {
        let darkness = min(max(model.darkness, 0.1), 0.9)
        return Color.black.opacity(darkness)
    }

    /// The app the clipping came from, and when.
    private var header: some View {
        HStack(spacing: 10) {
            if !model.source.isEmpty {
                Image(nsImage: model.icon ?? Self.appIcon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 30, height: 30)
                Text(verbatim: model.source)
                    .font(.headline)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .layoutPriority(1)
            }
            Spacer(minLength: 8)
            Text(verbatim: model.date)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.head)
        }
        .frame(height: 30)
        .padding(.horizontal, 4)
    }

    /// For an app whose icon Flycut doesn't know.
    private static let appIcon = NSWorkspace.shared.icon(for: .applicationBundle)

    /// The clipping's text, from its start, as much as fits.
    private var clipping: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: Self.cornerRadius - 10, style: .continuous)
                .fill(.black.opacity(0.22))
                .overlay {
                    RoundedRectangle(cornerRadius: Self.cornerRadius - 10, style: .continuous)
                        .strokeBorder(.white.opacity(0.08), lineWidth: 1)
                }

            if model.text.isEmpty {
                Image(systemName: isSearching ? "magnifyingglass" : "list.clipboard")
                    .font(.system(size: 34, weight: .light))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text(markedText)
                    .font(.system(size: 14))
                    .foregroundStyle(.primary)
                    .lineSpacing(2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
            }
        }
        .clipShape(.rect(cornerRadius: Self.cornerRadius - 10, style: .continuous))
    }

    /// Whether something was typed in the search field.
    private var isSearching: Bool {
        !(model.search ?? "").isEmpty
    }

    /// The clipping, with what was searched for marked wherever it occurs.
    private var markedText: AttributedString {
        var text = AttributedString(model.text)
        guard let search = model.search, !search.isEmpty else { return text }
        var rest = text.startIndex..<text.endIndex
        while let found = text[rest].range(of: search, options: .caseInsensitive) {
            text[found].backgroundColor = Color(red: 1, green: 0.84, blue: 0.24)
            text[found].foregroundColor = Color.black
            rest = found.upperBound..<text.endIndex
        }
        return text
    }

    /// "3 of 40".
    private var footer: some View {
        Text(verbatim: model.position)
            .monospacedDigit()
            .font(.callout.weight(.semibold))
        .padding(.horizontal, 14)
        .padding(.vertical, 5)
        .background(.white.opacity(0.12), in: .capsule)
    }
}

/// The search field at the top of the bezel, after F: what was typed, with a caret after it, or
/// a prompt before anything is typed. The keys reach AppController, not this view.
private struct SearchField: View {
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            ZStack(alignment: .leading) {
                if text.isEmpty {
                    Text("Search the history")
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
                HStack(spacing: 1) {
                    Text(verbatim: text)
                        .lineLimit(1)
                        .truncationMode(.head)
                    Caret()
                }
            }
            Spacer(minLength: 0)
        }
        .font(.system(size: 15))
        .padding(.horizontal, 12)
        .frame(height: 32)
        .background(.white.opacity(0.12), in: .capsule)
    }
}

/// A blinking text caret, as in a text field.
private struct Caret: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let isOn = Int(context.date.timeIntervalSinceReferenceDate * 2) % 2 == 0
            RoundedRectangle(cornerRadius: 1)
                .fill(Color.accentColor)
                .frame(width: 2, height: 18)
                .opacity(isOn ? 1 : 0)
        }
    }
}

/// A soft shadow around a shape that leaves the shape itself clear, so that the glass on it
/// still shows what is behind the window. (The window's own shadow would follow its rectangle.)
private struct OuterShadow: View {
    let shape: RoundedRectangle

    var body: some View {
        shape
            .fill(.black)
            .shadow(color: .black.opacity(0.35), radius: 16, y: 8)
            .mask {
                Rectangle()
                    .padding(-80)
                    .overlay(shape.blendMode(.destinationOut))
                    .compositingGroup()
            }
            .allowsHitTesting(false)
    }
}
