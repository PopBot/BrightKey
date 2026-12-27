#!/usr/bin/env swift
import AppKit
import Foundation

/// Generates a crisp, macOS-native full-color AppIcon.icns for BrightKey:
/// A deep twilight-to-indigo squircle with a luminous golden sun-and-display emblem.
func renderIcon(size: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: size, height: size)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    let s = CGFloat(size)

    // macOS icon safe inset (~10% padding for standard squircle proportions)
    let inset = s * 0.095
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = rect.width * 0.225

    // Background squircle with subtle depth gradient
    let bgPath = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        CGColor(red: 0.08, green: 0.11, blue: 0.22, alpha: 1.0),
        CGColor(red: 0.14, green: 0.18, blue: 0.34, alpha: 1.0),
        CGColor(red: 0.19, green: 0.22, blue: 0.38, alpha: 1.0)
    ] as CFArray
    let bgGradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.55, 1.0])!
    ctx.drawLinearGradient(
        bgGradient,
        start: CGPoint(x: s * 0.5, y: rect.minY),
        end: CGPoint(x: s * 0.5, y: rect.maxY),
        options: []
    )

    // Warm radial glow behind the sun
    let glowColors = [
        CGColor(red: 1.0, green: 0.78, blue: 0.28, alpha: 0.42),
        CGColor(red: 1.0, green: 0.62, blue: 0.18, alpha: 0.12),
        CGColor(red: 1.0, green: 0.62, blue: 0.18, alpha: 0.0)
    ] as CFArray
    let glowGradient = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 0.45, 1.0])!
    let sunCenter = CGPoint(x: s * 0.5, y: s * 0.54)
    ctx.drawRadialGradient(
        glowGradient,
        startCenter: sunCenter,
        startRadius: 0,
        endCenter: sunCenter,
        endRadius: s * 0.38,
        options: []
    )
    ctx.restoreGState()

    // Subtle inner rim highlight
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.16))
    ctx.setLineWidth(max(1.0, s * 0.012))
    ctx.strokePath()
    ctx.restoreGState()

    // Minimalist monitor frame silhouette in lower-center
    let monW = s * 0.54
    let monH = s * 0.36
    let monRect = CGRect(x: (s - monW) / 2, y: s * 0.34, width: monW, height: monH)
    let monPath = CGPath(roundedRect: monRect, cornerWidth: s * 0.045, cornerHeight: s * 0.045, transform: nil)
    ctx.saveGState()
    ctx.addPath(monPath)
    ctx.setFillColor(CGColor(red: 0.07, green: 0.09, blue: 0.16, alpha: 0.55))
    ctx.fillPath()
    ctx.addPath(monPath)
    ctx.setStrokeColor(CGColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 0.90))
    ctx.setLineWidth(max(1.5, s * 0.032))
    ctx.strokePath()
    ctx.restoreGState()

    // Monitor stand neck + base
    let standTop = monRect.minY
    let standBottom = s * 0.255
    ctx.saveGState()
    ctx.setStrokeColor(CGColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 0.88))
    ctx.setLineCap(.round)
    ctx.setLineWidth(max(1.5, s * 0.034))
    ctx.move(to: CGPoint(x: s * 0.5, y: standTop - s * 0.01))
    ctx.addLine(to: CGPoint(x: s * 0.5, y: standBottom))
    ctx.strokePath()

    ctx.setLineWidth(max(1.5, s * 0.032))
    ctx.move(to: CGPoint(x: s * 0.39, y: standBottom))
    ctx.addLine(to: CGPoint(x: s * 0.61, y: standBottom))
    ctx.strokePath()
    ctx.restoreGState()

    // Golden sun centered inside the monitor screen
    let center = CGPoint(x: monRect.midX, y: monRect.midY)
    let coreRadius = s * 0.068
    let rayInner = s * 0.096
    let rayOuter = s * 0.130

    let sunFillColors = [
        CGColor(red: 1.0, green: 0.92, blue: 0.52, alpha: 1.0),
        CGColor(red: 1.0, green: 0.72, blue: 0.20, alpha: 1.0)
    ] as CFArray
    let sunGradient = CGGradient(colorsSpace: colorSpace, colors: sunFillColors, locations: [0.0, 1.0])!

    ctx.saveGState()
    let coreRect = CGRect(x: center.x - coreRadius, y: center.y - coreRadius, width: coreRadius * 2, height: coreRadius * 2)
    ctx.addEllipse(in: coreRect)
    ctx.clip()
    ctx.drawLinearGradient(
        sunGradient,
        start: CGPoint(x: center.x, y: center.y + coreRadius),
        end: CGPoint(x: center.x, y: center.y - coreRadius),
        options: []
    )
    ctx.restoreGState()

    // 8 crisp sun rays
    ctx.saveGState()
    ctx.setStrokeColor(CGColor(red: 1.0, green: 0.84, blue: 0.36, alpha: 1.0))
    ctx.setLineCap(.round)
    ctx.setLineWidth(max(1.2, s * 0.025))
    for i in 0..<8 {
        let angle = CGFloat(i) * (.pi / 4.0)
        let p1 = CGPoint(x: center.x + cos(angle) * rayInner, y: center.y + sin(angle) * rayInner)
        let p2 = CGPoint(x: center.x + cos(angle) * rayOuter, y: center.y + sin(angle) * rayOuter)
        ctx.move(to: p1)
        ctx.addLine(to: p2)
    }
    ctx.strokePath()
    ctx.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let args = CommandLine.arguments
let outPath = args.count > 1 ? args[1] : "Resources/AppIcon.icns"
let iconsetDir = (NSTemporaryDirectory() as NSString).appendingPathComponent("BrightKey.iconset")
let fm = FileManager.default
try? fm.removeItem(atPath: iconsetDir)
try fm.createDirectory(atPath: iconsetDir, withIntermediateDirectories: true)

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, px) in specs {
    let rep = renderIcon(size: px)
    guard let png = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to render \(filename)")
    }
    try png.write(to: URL(fileURLWithPath: (iconsetDir as NSString).appendingPathComponent(filename)))
}

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconsetDir, "-o", outPath]
try process.run()
process.waitUntilExit()
try? fm.removeItem(atPath: iconsetDir)

if process.terminationStatus != 0 {
    fputs("iconutil failed with status \(process.terminationStatus)\n", stderr)
    exit(1)
}
print("Generated \(outPath)")
