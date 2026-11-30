// Generates Resources/AppIcon.icns: a dark tile with a glowing notch.
// Usage: swift scripts/make_icon.swift
import AppKit

let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func drawIcon(px: Int) -> Data {
    let s = CGFloat(px)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.scaleBy(x: s / 1024, y: s / 1024)

    // macOS icon grid: 824pt tile centred in 1024.
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)
    ctx.saveGState()
    ctx.addPath(tilePath)
    ctx.clip()

    let bg = CGGradient(colorsSpace: cs, colors: [
        CGColor(red: 0.13, green: 0.13, blue: 0.17, alpha: 1),
        CGColor(red: 0.04, green: 0.04, blue: 0.06, alpha: 1),
    ] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])

    // Warm light pouring down from the notch.
    let glow = CGGradient(colorsSpace: cs, colors: [
        CGColor(red: 1.0, green: 0.93, blue: 0.80, alpha: 1.0),
        CGColor(red: 1.0, green: 0.80, blue: 0.55, alpha: 0.55),
        CGColor(red: 1.0, green: 0.70, blue: 0.40, alpha: 0.0),
    ] as CFArray, locations: [0, 0.35, 1])!
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 860), startRadius: 0,
                           endCenter: CGPoint(x: 512, y: 860), endRadius: 560, options: [])

    // Bright band hugging the notch.
    let band = CGRect(x: 262, y: 700, width: 500, height: 260)
    ctx.addPath(CGPath(roundedRect: band, cornerWidth: 90, cornerHeight: 90, transform: nil))
    ctx.setFillColor(CGColor(red: 1.0, green: 0.95, blue: 0.86, alpha: 1))
    ctx.setShadow(offset: .zero, blur: 90, color: CGColor(red: 1, green: 0.85, blue: 0.6, alpha: 1))
    ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)

    // The notch itself.
    let notch = CGRect(x: 382, y: 790, width: 260, height: 200)
    ctx.addPath(CGPath(roundedRect: notch, cornerWidth: 54, cornerHeight: 54, transform: nil))
    ctx.setFillColor(CGColor(red: 0.02, green: 0.02, blue: 0.03, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    return rep.representation(using: .png, properties: [:])!
}

for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try drawIcon(px: base * scale).write(to: iconset.appendingPathComponent(name))
    }
}

let output = root.appendingPathComponent("Resources/AppIcon.icns")
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", output.path]
try iconutil.run()
iconutil.waitUntilExit()
try drawIcon(px: 512).write(to: root.appendingPathComponent("Resources/AppIcon-preview.png"))
print(iconutil.terminationStatus == 0 ? "✅ \(output.path)" : "iconutil failed")
