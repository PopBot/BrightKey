import AppKit
import CoreGraphics

/// Native-style translucent 16-segment Brightness OSD shown transiently on the Target Display.
public final class BrightnessOSD {
    private var panel: NSPanel?
    private var contentView: OSDContentView?
    private var hideWorkItem: DispatchWorkItem?

    private static let osdSize = NSSize(width: 200, height: 200)
    private static let hideDelay: TimeInterval = 1.15

    public init() {}

    public func show(for display: ExternalDisplayState) {
        DispatchQueue.main.async { [weak self] in
            self?.presentOnMainThread(for: display)
        }
    }

    private func presentOnMainThread(for display: ExternalDisplayState) {
        let panel = ensurePanel()
        contentView?.update(display: display)

        if let screen = screen(for: display.id) ?? NSScreen.main {
            let frame = screen.frame
            let x = frame.midX - Self.osdSize.width / 2.0
            let y = frame.minY + max(120.0, frame.height * 0.14)
            panel.setFrameOrigin(NSPoint(x: x.rounded(), y: y.rounded()))
        }

        hideWorkItem?.cancel()
        panel.alphaValue = 1.0
        panel.orderFrontRegardless()

        let workItem = DispatchWorkItem { [weak self] in
            guard let self, let panel = self.panel else { return }
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.28
                panel.animator().alphaValue = 0.0
            }, completionHandler: {
                if panel.alphaValue <= 0.01 {
                    panel.orderOut(nil)
                }
            })
        }
        hideWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.hideDelay, execute: workItem)
    }

    private func ensurePanel() -> NSPanel {
        if let existing = panel {
            return existing
        }

        let rect = NSRect(origin: .zero, size: Self.osdSize)
        let newPanel = NSPanel(
            contentRect: rect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = true
        newPanel.ignoresMouseEvents = true
        newPanel.level = .screenSaver
        newPanel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]

        let visualEffect = NSVisualEffectView(frame: rect)
        visualEffect.material = .hudWindow
        visualEffect.blendingMode = .behindWindow
        visualEffect.state = .active
        visualEffect.wantsLayer = true
        visualEffect.layer?.cornerRadius = 18.0
        visualEffect.layer?.masksToBounds = true

        let osdView = OSDContentView(frame: rect)
        visualEffect.addSubview(osdView)
        newPanel.contentView = visualEffect

        self.panel = newPanel
        self.contentView = osdView
        return newPanel
    }

    private func screen(for displayID: CGDirectDisplayID) -> NSScreen? {
        NSScreen.screens.first { screen in
            guard let num = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
                return false
            }
            return CGDirectDisplayID(num.uint32Value) == displayID
        }
    }
}

/// Custom lightweight view rendering the native-style sun icon, 16-segment brightness bar, and subtle caption.
private final class OSDContentView: NSView {
    private var level: Double = 0.5
    private var mode: BrightnessMode = .ddc
    private var label: String = ""

    func update(display: ExternalDisplayState) {
        self.level = display.level
        self.mode = display.mode
        switch display.mode {
        case .ddc:
            self.label = "\(display.displayPercentage)%"
        case .subZero:
            self.label = "Sub-Zero"
        case .software:
            self.label = "\(display.displayPercentage)% · SW"
        }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        // Draw crisp sun or moon icon in upper-center
        let symbolName = (mode == .subZero) ? "moon.fill" : "sun.max.fill"
        let config = NSImage.SymbolConfiguration(pointSize: 58, weight: .regular)
        if let symbol = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Brightness")?.withSymbolConfiguration(config) {
            let tintColor: NSColor = (mode == .subZero)
                ? NSColor.labelColor.withAlphaComponent(0.72)
                : NSColor.labelColor.withAlphaComponent(0.92)
            let tinted = symbol.copy() as! NSImage
            tinted.lockFocus()
            tintColor.set()
            NSRect(origin: .zero, size: tinted.size).fill(using: .sourceAtop)
            tinted.unlockFocus()

            let drawRect = NSRect(
                x: (bounds.width - tinted.size.width) / 2.0,
                y: 86.0 + (72.0 - tinted.size.height) / 2.0,
                width: tinted.size.width,
                height: tinted.size.height
            )
            tinted.draw(in: drawRect)
        }

        // Subtle label above the segmented bar
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            .foregroundColor: NSColor.labelColor.withAlphaComponent(0.75)
        ]
        let attrStr = NSAttributedString(string: label, attributes: attrs)
        let strSize = attrStr.size()
        attrStr.draw(at: NSPoint(x: (bounds.width - strSize.width) / 2.0, y: 46.0))

        // 16-segment progress bar matching native macOS brightness HUD
        let segmentCount = 16
        let barPaddingX: CGFloat = 18.0
        let barWidth = bounds.width - barPaddingX * 2.0
        let barHeight: CGFloat = 8.0
        let barY: CGFloat = 24.0
        let gap: CGFloat = 2.0
        let segWidth = (barWidth - gap * CGFloat(segmentCount - 1)) / CGFloat(segmentCount)

        // Track background
        let trackRect = NSRect(x: barPaddingX - 2, y: barY - 2, width: barWidth + 4, height: barHeight + 4)
        NSColor.black.withAlphaComponent(0.28).setFill()
        NSBezierPath(roundedRect: trackRect, xRadius: 3, yRadius: 3).fill()

        // Filled segments (supports fractional fine steps)
        let effectiveFraction: Double
        if mode == .subZero {
            // In Sub-Zero Dimming, show faint 1..4 dim segments from the left
            effectiveFraction = max(0.0, (level - BrightnessCurve.subZeroMinimum) / (0.0 - BrightnessCurve.subZeroMinimum)) * 0.25
        } else {
            effectiveFraction = min(max(level, 0.0), 1.0)
        }

        let filledExact = effectiveFraction * Double(segmentCount)
        let activeColor: NSColor = (mode == .subZero)
            ? NSColor.systemIndigo.withAlphaComponent(0.85)
            : NSColor.white.withAlphaComponent(0.95)

        for i in 0..<segmentCount {
            let x = barPaddingX + CGFloat(i) * (segWidth + gap)
            let fillAmount = min(max(filledExact - Double(i), 0.0), 1.0)
            if fillAmount > 0.01 {
                let segRect = NSRect(x: x, y: barY, width: segWidth * CGFloat(fillAmount), height: barHeight)
                activeColor.setFill()
                NSBezierPath(rect: segRect).fill()
            }
        }
    }
}
