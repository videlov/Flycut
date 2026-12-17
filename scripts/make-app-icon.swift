// Writes AppIcon.icon, the Liquid Glass app icon: icon.json plus one SVG per layer.
// Run from the repository root: swift scripts/make-app-icon.swift [AppIcon.icon]
// The layers can be refined in Icon Composer (Xcode → Open Developer Tool → Icon Composer).
//
// The design: a stack of three clippings on light gray, each turned a little. The two behind are red,
// Flycut's colour; the one in front is white, with lines of text, one of them marked yellow like a
// match in the popup's search. The colour menu bar icon is the same stack (MenuIcons.stack in
// UI/MenuIcons.swift).

import Foundation

let canvas = 1024.0

// MARK: SVG helpers

func svg(_ body: String) -> String {
    """
    <svg xmlns="http://www.w3.org/2000/svg" width="\(Int(canvas))" height="\(Int(canvas))" viewBox="0 0 \(Int(canvas)) \(Int(canvas))">
    \(body)
    </svg>

    """
}

func f(_ v: Double) -> String { String(format: "%.2f", v) }

/// A rectangle with rounded corners, as a path.
func roundedRect(x: Double, y: Double, width: Double, height: Double, radius r: Double) -> String {
    """
    M\(f(x + r)) \(f(y))H\(f(x + width - r))A\(f(r)) \(f(r)) 0 0 1 \(f(x + width)) \(f(y + r))\
    V\(f(y + height - r))A\(f(r)) \(f(r)) 0 0 1 \(f(x + width - r)) \(f(y + height))\
    H\(f(x + r))A\(f(r)) \(f(r)) 0 0 1 \(f(x)) \(f(y + height - r))\
    V\(f(y + r))A\(f(r)) \(f(r)) 0 0 1 \(f(x + r)) \(f(y))Z
    """
}

/// A rectangle with fully rounded ends, as a path.
func capsule(x: Double, y: Double, width: Double, height: Double) -> String {
    roundedRect(x: x, y: y, width: width, height: height, radius: min(width, height) / 2)
}

/// A filled path.
func path(_ d: String, _ fill: String) -> String { "<path d=\"\(d)\" fill=\"\(fill)\"/>" }

/// The body turned by `degrees` about (x, y): clockwise on screen, as SVG's y points down.
func turned(_ degrees: Double, aboutX x: Double, y: Double, _ body: String) -> String {
    "<g transform=\"rotate(\(f(degrees)) \(f(x)) \(f(y)))\">\(body)</g>"
}

// MARK: Design

// three clippings of 420 × 540 pixels: the back one turned 16° to the left, the middle one 6°,
// the front one 5° to the right
let cardWidth = 420.0, cardHeight = 540.0, cardRadius = 48.0

/// A clipping centred on (x, y), as a path.
func card(centerX x: Double, y: Double) -> String {
    roundedRect(x: x - cardWidth / 2, y: y - cardHeight / 2, width: cardWidth, height: cardHeight, radius: cardRadius)
}

let frontX = 556.0, frontY = 520.0
// five lines of text on the front clipping; the third is marked as a search match
var lines = ""
var mark = ""
let lineX = frontX - cardWidth / 2 + 62, firstLineY = frontY - cardHeight / 2 + 96
for (line, width) in [280.0, 220, 296, 190, 250].enumerated() {
    let y = firstLineY + Double(line) * 72
    if line == 2 {
        mark = roundedRect(x: lineX - 18, y: y - 16, width: width + 36, height: 56, radius: 20)
    }
    lines += capsule(x: lineX, y: y, width: width, height: 24)
}

let red = "#E0342B", darkRed = "#B8241D", white = "#FFFFFF", gray = "#9AA3B2", yellow = "#FFD43B"

// the layers, the top one first
let layers: [(name: String, body: String, shadow: Double, translucency: Double)] = [
    ("lines", turned(5, aboutX: frontX, y: frontY, path(mark, yellow) + path(lines, gray)), 0.2, 0.05),
    ("front", turned(5, aboutX: frontX, y: frontY, path(card(centerX: frontX, y: frontY), white)), 0.5, 0.1),
    ("middle", turned(-6, aboutX: 500, y: 540, path(card(centerX: 500, y: 540), red)), 0.4, 0.2),
    ("back", turned(-16, aboutX: 462, y: 566, path(card(centerX: 462, y: 566), darkRed)), 0.4, 0.2),
]

// MARK: icon.json

func group(_ name: String, shadow: Double, translucency: Double) -> String {
    """
        {
          "layers" : [
            {
              "glass" : true,
              "image-name" : "\(name).svg",
              "name" : "\(name)"
            }
          ],
          "shadow" : {
            "kind" : "neutral",
            "opacity" : \(shadow)
          },
          "translucency" : {
            "enabled" : true,
            "value" : \(translucency)
          }
        }
    """
}

let iconJSON = """
{
  "fill" : {
    "linear-gradient" : [
      "display-p3:0.97000,0.97000,0.98000,1.00000",
      "display-p3:0.80000,0.82000,0.86000,1.00000"
    ]
  },
  "groups" : [
\(layers.map { group($0.name, shadow: $0.shadow, translucency: $0.translucency) }.joined(separator: ",\n"))
  ],
  "supported-platforms" : {
    "squares" : [
      "macOS"
    ]
  }
}

"""

// MARK: Write

let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.icon")
let assets = out.appendingPathComponent("Assets")
// no layer of an earlier design may stay behind
if out.pathExtension == "icon" { try? FileManager.default.removeItem(at: assets) }
try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
try iconJSON.write(to: out.appendingPathComponent("icon.json"), atomically: true, encoding: .utf8)
for layer in layers {
    try svg(layer.body).write(to: assets.appendingPathComponent("\(layer.name).svg"), atomically: true, encoding: .utf8)
}
print("Wrote \(out.path)")
