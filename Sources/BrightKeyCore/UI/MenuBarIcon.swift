import AppKit

/// Draws a crisp native monochrome template Menu Bar icon for BrightKey
/// (a minimalist monitor outline containing a radiant sun glyph).
public enum MenuBarIcon {
    public static func makeTemplateImage() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.labelColor.setStroke()
            NSColor.labelColor.setFill()

            // Monitor bezel
            let bezel = NSRect(x: 1.5, y: 4.5, width: 15.0, height: 11.0)
            let bezelPath = NSBezierPath(roundedRect: bezel, xRadius: 2.0, yRadius: 2.0)
            bezelPath.lineWidth = 1.4
            bezelPath.stroke()

            // Monitor stand neck + base
            let stand = NSBezierPath()
            stand.lineWidth = 1.4
            stand.lineCapStyle = .round
            stand.move(to: NSPoint(x: 9.0, y: 4.5))
            stand.line(to: NSPoint(x: 9.0, y: 2.2))
            stand.move(to: NSPoint(x: 6.2, y: 2.0))
            stand.line(to: NSPoint(x: 11.8, y: 2.0))
            stand.stroke()

            // Sun core centered inside bezel
            let center = NSPoint(x: bezel.midX, y: bezel.midY)
            let coreRadius: CGFloat = 1.85
            let coreRect = NSRect(
                x: center.x - coreRadius,
                y: center.y - coreRadius,
                width: coreRadius * 2,
                height: coreRadius * 2
            )
            NSBezierPath(ovalIn: coreRect).fill()

            // 8 crisp sun rays
            let rays = NSBezierPath()
            rays.lineWidth = 1.15
            rays.lineCapStyle = .round
            let inner: CGFloat = 2.85
            let outer: CGFloat = 3.9
            for i in 0..<8 {
                let angle = CGFloat(i) * (.pi / 4.0)
                rays.move(to: NSPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
                rays.line(to: NSPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer))
            }
            rays.stroke()

            return true
        }
        image.isTemplate = true
        return image
    }
}
