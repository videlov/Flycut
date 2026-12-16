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

/// What the bezel shows: one clipping, where it is in the list, and where it came from.
final class BezelModel: ObservableObject {
    @Published var text = ""
    /// "3 of 40", or "Empty".
    @Published var position = ""
    @Published var source = ""
    @Published var date = ""
    @Published var icon: NSImage?
    @Published var isFavorites = false
    /// The "bezelAlpha" setting, from 0.1 (light glass) to 0.9 (nearly opaque).
    @Published var darkness = 0.25
    @Published var showsSource = true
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

    @objc var isFavorites: Bool {
        get { model.isFavorites }
        set { model.isFavorites = newValue }
    }

    @objc var darkness: Double {
        get { model.darkness }
        set { model.darkness = newValue }
    }

    @objc var showsSource: Bool {
        get { model.showsSource }
        set { model.showsSource = newValue }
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

    private var showsHeader: Bool {
        model.showsSource && (!model.source.isEmpty || model.isFavorites)
    }

    /// Darker with a higher "bezelAlpha"; amber for the favorites.
    private var tint: Color {
        let darkness = min(max(model.darkness, 0.1), 0.9)
        if model.isFavorites {
            return Color(red: 0.62, green: 0.46, blue: 0.0).opacity(0.35 + darkness * 0.6)
        }
        return Color.black.opacity(darkness)
    }

    /// The app the clipping came from, and when.
    private var header: some View {
        HStack(spacing: 10) {
            if let icon = model.icon, !model.source.isEmpty {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 30, height: 30)
            }
            Text(verbatim: model.source)
                .font(.headline)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(1)
            Spacer(minLength: 8)
            if model.isFavorites {
                Label("Favorites", systemImage: "star.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.yellow)
                    .lineLimit(1)
            } else {
                Text(verbatim: model.date)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
        }
        .padding(.horizontal, 4)
    }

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
                Image(systemName: "list.clipboard")
                    .font(.system(size: 34, weight: .light))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text(verbatim: model.text)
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

    /// "3 of 40".
    private var footer: some View {
        HStack(spacing: 6) {
            if model.isFavorites && !showsHeader {
                Image(systemName: "star.fill")
                    .foregroundStyle(.yellow)
            }
            Text(verbatim: model.position)
                .monospacedDigit()
        }
        .font(.callout.weight(.semibold))
        .padding(.horizontal, 14)
        .padding(.vertical, 5)
        .background(.white.opacity(0.12), in: .capsule)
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
