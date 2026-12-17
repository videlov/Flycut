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

    /// The menu bar icon: the stack of clippings of the app icon, in colour. While Flycut ignores the
    /// clipboard (Option-click), the same shape crossed out, in the menu bar's own colour, which says "inactive".
    @objc static func statusImage(paused: Bool) -> NSImage {
        let result: NSImage
        if paused {
            result = crossedOut(stack(template: true))
            result.isTemplate = true
        } else {
            result = stack(template: false)
        }
        result.accessibilityDescription = paused
            ? NSLocalizedString("Flycut (paused)", comment: "Menu bar icon while Flycut ignores the clipboard")
            : "Flycut"
        return result
    }

    /// Gives a menu item an SF Symbol, shown also where macOS 27 hides menu images by default.
    @objc static func setSymbol(_ name: String, on item: NSMenuItem) {
        item.image = NSImage(systemSymbolName: name, accessibilityDescription: nil)
        if #available(macOS 27, *) {
            item.preferredImageVisibility = .visible
        }
    }

    /// The app icon in the menu bar: a stack of three clippings, two red ones behind and a white one in
    /// front, with lines of text, one of them marked yellow like a match in the popup's search. As a
    /// template image, the clippings behind are solid and the one in front is an outline with three
    /// lines, set apart from them by a narrow gap.
    private static func stack(template: Bool) -> NSImage {
        // drawn flipped (y down), each clipping centred on its own origin
        NSImage(size: NSSize(width: 20, height: 16), flipped: true) { _ in
            let ink = NSColor.black
            let edge = NSColor(white: 0, alpha: 0.32)
            let card = centered(width: 8.6, height: 11.4, radius: 1.4)

            turned(-16, at: NSPoint(x: 7.0, y: 8.5)) {
                fill(card, template ? ink : NSColor(srgbRed: 0.70, green: 0.13, blue: 0.10, alpha: 1))
                if !template { stroke(card, edge, width: 0.5) }
            }
            turned(-6, at: NSPoint(x: 8.9, y: 8.2)) {
                fill(card, template ? ink : NSColor(srgbRed: 0.88, green: 0.20, blue: 0.17, alpha: 1))
                if !template { stroke(card, edge, width: 0.5) }
            }
            turned(5, at: NSPoint(x: 12.4, y: 8.0)) {
                if template {
                    // the gap around the front clipping, then its outline
                    NSGraphicsContext.current?.compositingOperation = .destinationOut
                    fill(centered(width: 10.4, height: 13.2, radius: 2.2), ink)
                    NSGraphicsContext.current?.compositingOperation = .sourceOver
                    stroke(centered(width: 8.4, height: 11.2, radius: 1.3), ink, width: 1.2)
                    textLines(at: [-2.6, 0, 2.6], from: -2.4, widths: [4.6, 3.4, 4.2], marked: nil,
                              color: ink, lineWidth: 1.1)
                } else {
                    fill(card, .white)
                    stroke(card, edge, width: 0.5)
                    textLines(at: [-3.2, -1.0, 1.2, 3.4], from: -2.6, widths: [5.0, 4.0, 5.2, 3.2], marked: 1,
                              color: NSColor(srgbRed: 0.56, green: 0.60, blue: 0.67, alpha: 1), lineWidth: 0.9)
                }
            }
            return true
        }
    }

    /// Lines of text starting at x, one at each y; the line `marked` gets a yellow mark behind it.
    private static func textLines(at ys: [CGFloat], from x: CGFloat, widths: [CGFloat], marked: Int?,
                                  color: NSColor, lineWidth: CGFloat) {
        for (line, y) in ys.enumerated() {
            if line == marked {
                let mark = NSRect(x: x - 0.7, y: y - 1.25, width: widths[line] + 1.4, height: 2.5)
                fill(NSBezierPath(roundedRect: mark, xRadius: 1.25, yRadius: 1.25),
                     NSColor(srgbRed: 1.0, green: 0.80, blue: 0.16, alpha: 1))
            }
            let text = NSBezierPath()
            text.lineCapStyle = .round
            text.move(to: NSPoint(x: x, y: y))
            text.line(to: NSPoint(x: x + widths[line], y: y))
            stroke(text, color, width: lineWidth)
        }
    }

    /// A rectangle with rounded corners, centred on the origin.
    private static func centered(width: CGFloat, height: CGFloat, radius: CGFloat) -> NSBezierPath {
        NSBezierPath(roundedRect: NSRect(x: -width / 2, y: -height / 2, width: width, height: height),
                     xRadius: radius, yRadius: radius)
    }

    /// Draws with the origin moved to `point` and turned by `degrees` (clockwise in a flipped image).
    private static func turned(_ degrees: CGFloat, at point: NSPoint, _ draw: () -> Void) {
        NSGraphicsContext.saveGraphicsState()
        let transform = NSAffineTransform()
        transform.translateX(by: point.x, yBy: point.y)
        transform.rotate(byDegrees: degrees)
        transform.concat()
        draw()
        NSGraphicsContext.restoreGraphicsState()
    }

    private static func fill(_ path: NSBezierPath, _ color: NSColor) {
        color.setFill()
        path.fill()
    }

    private static func stroke(_ path: NSBezierPath, _ color: NSColor, width: CGFloat) {
        color.setStroke()
        path.lineWidth = width
        path.stroke()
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
