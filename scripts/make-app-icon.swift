// Writes AppIcon.icon, the Liquid Glass app icon: icon.json plus one SVG per layer.
// Run from the repository root: swift scripts/make-app-icon.swift [AppIcon.icon] [design]
// The layers can be refined in Icon Composer (Xcode → Open Developer Tool → Icon Composer).
//
// The design: three lockers side by side, each with vents at the top and a handle, and a clipping
// sticking out of the middle one; the colour menu bar icon is the same (MenuIcons.colorLockers in
// UI/MenuIcons.swift). Flycut's icon has always been a red locker. The design "light" (the default)
// has red doors on light gray; "red" has frosted glass doors on red; "red-plain" leaves out the clipping.

import Foundation

let canvas = 1024.0
let center = canvas / 2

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

// MARK: Design

let design = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "light"
let light = design.hasPrefix("light")
let withClipping = !design.hasSuffix("plain")

// three doors of 200 × 520 pixels, 26 apart
let doorWidth = 200.0, doorHeight = 520.0, gap = 26.0
let bankWidth = 3 * doorWidth + 2 * gap
let left = center - bankWidth / 2
let top = center - doorHeight / 2 + (withClipping ? 40 : 0)

var doors = ""
var details = ""
for door in 0..<3 {
    let x = left + Double(door) * (doorWidth + gap)
    doors += roundedRect(x: x, y: top, width: doorWidth, height: doorHeight, radius: 44)
    // two vents near the top
    for vent in 0..<2 {
        details += capsule(x: x + 44, y: top + 70 + Double(vent) * 56, width: doorWidth - 88, height: 26)
    }
    // the handle, on the right of the door
    details += capsule(x: x + doorWidth - 58, y: top + doorHeight / 2 - 30, width: 26, height: 96)
}

// a clipping: a sheet with lines of text, behind the middle door and sticking out of its top
let sheetWidth = 230.0, sheetHeight = 300.0
let sheetX = center - sheetWidth / 2 + 30, sheetY = top - 170
var sheet = roundedRect(x: sheetX, y: sheetY, width: sheetWidth, height: sheetHeight, radius: 26)
var sheetLines = ""
for line in 0..<3 {
    let width = [150.0, 120.0, 140.0][line]
    sheetLines += capsule(x: sheetX + 40, y: sheetY + 44 + Double(line) * 44, width: width, height: 20)
}

let red = "#E0342B", white = "#FFFFFF"
let doorsSVG = svg("<path d=\"\(doors)\" fill=\"\(light ? red : white)\"/>")
let detailsSVG = svg("<path d=\"\(details)\" fill=\"\(light ? white : red)\"/>")
let sheetSVG = svg("""
<g transform="rotate(8 \(f(sheetX + sheetWidth / 2)) \(f(sheetY + sheetHeight / 2)))">
<path d="\(sheet)" fill="#FFFFFF"/>
<path d="\(sheetLines)" fill="#9AA3B2"/>
</g>
""")

// MARK: icon.json

let fill = light
    ? ["display-p3:0.97000,0.97000,0.98000,1.00000", "display-p3:0.80000,0.82000,0.86000,1.00000"]
    : ["display-p3:1.00000,0.48000,0.40000,1.00000", "display-p3:0.78000,0.14000,0.14000,1.00000"]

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

var groups = [group("details", shadow: 0.3, translucency: 0.1), group("doors", shadow: 0.5, translucency: 0.25)]
if withClipping {
    groups.append(group("clipping", shadow: 0.4, translucency: 0.2))
}

let iconJSON = """
{
  "fill" : {
    "linear-gradient" : [
      "\(fill[0])",
      "\(fill[1])"
    ]
  },
  "groups" : [
\(groups.joined(separator: ",\n"))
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
try doorsSVG.write(to: assets.appendingPathComponent("doors.svg"), atomically: true, encoding: .utf8)
try detailsSVG.write(to: assets.appendingPathComponent("details.svg"), atomically: true, encoding: .utf8)
if withClipping {
    try sheetSVG.write(to: assets.appendingPathComponent("clipping.svg"), atomically: true, encoding: .utf8)
}
print("Wrote \(out.path) (\(design))")
