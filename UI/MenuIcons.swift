//
//  MenuIcons.swift
//  Flycut
//
//  Flycut by Gennadiy Potapov and contributors. Based on Jumpcut by Steve Cook.
//
//  This code is open-source software subject to the MIT License; see the homepage
//  at <https://github.com/TermiT/Flycut> for details.
//

import AppKit

/// The icons of the menu bar item and of the status menu.
@objc(FCMenuIcons)
final class MenuIcons: NSObject {

    /// The choices of the "menuIcon" setting. The first numbers are the ones Flycut 1 stored: a
    /// colour and a black locker, white and black scissors. All but the colour one are template
    /// images, so that they follow the menu bar's appearance.
    enum Style: Int, CaseIterable {
        case color = 0, filledLockers = 1, scissors = 2, clipboard = 3, lockers = 4

        /// The order in the Settings window.
        static var allCases: [Style] { [.color, .lockers, .filledLockers, .scissors, .clipboard] }

        var title: String {
            switch self {
            case .color: NSLocalizedString("Lockers, in color", comment: "Menu bar icon")
            case .lockers: NSLocalizedString("Lockers", comment: "Menu bar icon")
            case .filledLockers: NSLocalizedString("Lockers, filled", comment: "Menu bar icon")
            case .scissors: NSLocalizedString("Scissors", comment: "Menu bar icon")
            case .clipboard: NSLocalizedString("Clipboard", comment: "Menu bar icon")
            }
        }
    }

    /// The menu bar icon; crossed out while Flycut ignores the clipboard (Option-click).
    @objc static func statusImage(style: Int, disabled: Bool) -> NSImage {
        let style = Style(rawValue: style) ?? .color
        let result: NSImage
        if style == .color && disabled {
            // paused: the same shape in the menu bar's own colour, which says "inactive"
            result = crossedOut(lockers(filled: true))
            result.isTemplate = true
        } else {
            let base = image(for: style)
            result = disabled ? crossedOut(base) : base
            result.isTemplate = style != .color
        }
        result.accessibilityDescription = disabled
            ? NSLocalizedString("Flycut (paused)", comment: "Menu bar icon while Flycut ignores the clipboard")
            : "Flycut"
        return result
    }

    static func image(for style: Style) -> NSImage {
        switch style {
        case .color: return colorLockers()
        case .lockers: return lockers(filled: false)
        case .filledLockers: return lockers(filled: true)
        case .scissors: return symbol("scissors")
        case .clipboard: return symbol("list.clipboard")
        }
    }

    /// Gives a menu item an SF Symbol, shown also where macOS 27 hides menu images by default.
    @objc static func setSymbol(_ name: String, on item: NSMenuItem) {
        item.image = NSImage(systemSymbolName: name, accessibilityDescription: nil)
        if #available(macOS 27, *) {
            item.preferredImageVisibility = .visible
        }
    }

    private static func symbol(_ name: String) -> NSImage {
        let configuration = NSImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        return NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration) ?? lockers(filled: false)
    }

    /// Three lockers side by side, each with vents at the top and a handle: Flycut's icon,
    /// drawn as a template image.
    private static func lockers(filled: Bool) -> NSImage {
        NSImage(size: NSSize(width: 20, height: 16), flipped: false) { rect in
            let line: CGFloat = 1.5
            let outer = rect.insetBy(dx: line / 2, dy: line / 2)
            let frame = NSBezierPath(roundedRect: outer, xRadius: 2, yRadius: 2)
            NSColor.black.set()
            if filled {
                frame.fill()
                // the details are cut out of the solid block
                NSGraphicsContext.current?.compositingOperation = .destinationOut
            } else {
                frame.lineWidth = line
                frame.stroke()
            }

            let doors = 3
            let doorWidth = outer.width / CGFloat(doors)
            let seams = NSBezierPath()
            seams.lineWidth = filled ? 1.25 : line
            let details = NSBezierPath()
            details.lineWidth = 1
            details.lineCapStyle = .round
            let handles = NSBezierPath()
            handles.lineWidth = 1.5
            handles.lineCapStyle = .round

            for door in 0..<doors {
                let x = outer.minX + CGFloat(door) * doorWidth
                if door > 0 {
                    seams.move(to: NSPoint(x: x, y: outer.minY))
                    seams.line(to: NSPoint(x: x, y: outer.maxY))
                }
                for vent in 0..<2 {
                    let y = outer.maxY - 3 - CGFloat(vent) * 2
                    details.move(to: NSPoint(x: x + 2.25, y: y))
                    details.line(to: NSPoint(x: x + doorWidth - 2.25, y: y))
                }
                handles.move(to: NSPoint(x: x + doorWidth - 2.5, y: outer.midY - 1.75))
                handles.line(to: NSPoint(x: x + doorWidth - 2.5, y: outer.midY + 0.75))
            }
            seams.stroke()
            details.stroke()
            handles.stroke()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            return true
        }
    }

    /// The app icon in the menu bar: three red lockers with white vents and handles, and a clipping
    /// sticking out of the middle one.
    private static func colorLockers() -> NSImage {
        NSImage(size: NSSize(width: 20, height: 16), flipped: false) { _ in
            let doorWidth: CGFloat = 5.6, gap: CGFloat = 0.9, doorHeight: CGFloat = 10.8, bottom: CGFloat = 0.3
            let left = (20 - (3 * doorWidth + 2 * gap)) / 2

            // the clipping, behind the middle door and tilted, as in the app icon
            NSGraphicsContext.saveGraphicsState()
            let tilt = NSAffineTransform()
            tilt.translateX(by: 10, yBy: 11.2)
            tilt.rotate(byDegrees: -8)
            tilt.concat()
            let sheet = NSBezierPath(roundedRect: NSRect(x: -3, y: -4.2, width: 6, height: 8.4), xRadius: 0.8, yRadius: 0.8)
            NSColor.white.setFill()
            sheet.fill()
            NSColor(white: 0, alpha: 0.3).setStroke()
            sheet.lineWidth = 0.5
            sheet.stroke()
            let text = NSBezierPath()
            text.lineWidth = 0.7
            text.lineCapStyle = .round
            text.move(to: NSPoint(x: -1.6, y: 2.4))
            text.line(to: NSPoint(x: 1.6, y: 2.4))
            NSColor(white: 0.55, alpha: 1).setStroke()
            text.stroke()
            NSGraphicsContext.restoreGraphicsState()

            // the doors
            let red = NSGradient(starting: NSColor(srgbRed: 0.95, green: 0.34, blue: 0.28, alpha: 1),
                                 ending: NSColor(srgbRed: 0.80, green: 0.15, blue: 0.12, alpha: 1))!
            let details = NSBezierPath()
            details.lineWidth = 0.9
            details.lineCapStyle = .round
            for door in 0..<3 {
                let rect = NSRect(x: left + CGFloat(door) * (doorWidth + gap), y: bottom, width: doorWidth, height: doorHeight)
                let shape = NSBezierPath(roundedRect: rect, xRadius: 1.2, yRadius: 1.2)
                red.draw(in: shape, angle: -90)
                NSColor(white: 0, alpha: 0.25).setStroke()
                shape.lineWidth = 0.5
                shape.stroke()
                for vent in 0..<2 {
                    let y = rect.maxY - 2.2 - CGFloat(vent) * 1.5
                    details.move(to: NSPoint(x: rect.minX + 1.4, y: y))
                    details.line(to: NSPoint(x: rect.maxX - 1.4, y: y))
                }
                details.move(to: NSPoint(x: rect.midX, y: rect.minY + 3.4))
                details.line(to: NSPoint(x: rect.midX, y: rect.minY + 5.8))
            }
            NSColor.white.setStroke()
            details.stroke()
            return true
        }
    }

    /// The image with a slash through it, as in SF Symbols' ".slash" variants.
    private static func crossedOut(_ image: NSImage) -> NSImage {
        let size = image.size
        return NSImage(size: size, flipped: false) { rect in
            image.draw(in: rect)
            let start = NSPoint(x: rect.minX + 1.5, y: rect.maxY - 1)
            let end = NSPoint(x: rect.maxX - 1.5, y: rect.minY + 1)
            let slash = NSBezierPath()
            slash.lineCapStyle = .round
            slash.move(to: start)
            slash.line(to: end)

            // a gap on either side of the slash, then the slash
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            slash.lineWidth = 4.5
            NSColor.black.set()
            slash.stroke()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            slash.lineWidth = 1.5
            slash.stroke()
            return true
        }
    }
}
