import AppKit
import CoreGraphics

/// Pure AppKit Menu Bar Item (`NSStatusItem` + `NSMenu`) with minimal resource footprint:
/// - Shows connected external displays with live mode indicator (DDC/CI, Sub-Zero, or Software)
/// - Embedded native brightness slider per external display
/// - Synced "Launch at Login" checkmark (`SMAppService.mainApp`)
/// - Accessibility permission shortcut when not yet granted
public final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let displayManager: DisplayManager
    private let accessibilityManager: AccessibilityManager
    private let launchAtLoginManager: LaunchAtLoginManager
    private let onRefreshRequested: () -> Void

    private var sliderViews: [CGDirectDisplayID: DisplaySliderMenuView] = [:]

    public init(
        displayManager: DisplayManager,
        accessibilityManager: AccessibilityManager,
        launchAtLoginManager: LaunchAtLoginManager,
        onRefreshRequested: @escaping () -> Void
    ) {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.displayManager = displayManager
        self.accessibilityManager = accessibilityManager
        self.launchAtLoginManager = launchAtLoginManager
        self.onRefreshRequested = onRefreshRequested
        super.init()

        if let button = statusItem.button {
            button.image = MenuBarIcon.makeTemplateImage()
            button.toolTip = "BrightKey — External Display Brightness"
        }

        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    public func syncVisibleSliders() {
        for display in displayManager.externalDisplays {
            sliderViews[display.id]?.update(display: display)
        }
    }

    // MARK: - NSMenuDelegate

    public func menuWillOpen(_ menu: NSMenu) {
        rebuildMenu(menu)
    }

    private func rebuildMenu(_ menu: NSMenu) {
        menu.removeAllItems()
        sliderViews.removeAll()

        // Accessibility warning if permission is missing
        if !accessibilityManager.isTrusted {
            let permItem = NSMenuItem(
                title: "Grant Accessibility Permission…",
                action: #selector(openAccessibilitySettings),
                keyEquivalent: ""
            )
            permItem.target = self
            permItem.image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: nil)
            menu.addItem(permItem)
            menu.addItem(.separator())
        }

        let displays = displayManager.externalDisplays
        if displays.isEmpty {
            let emptyItem = NSMenuItem(title: "No External Display Detected", action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            menu.addItem(emptyItem)
        } else {
            for display in displays {
                let sliderView = DisplaySliderMenuView(display: display) { [weak self] newValue in
                    self?.displayManager.setBrightness(newValue, for: display.id)
                }
                sliderViews[display.id] = sliderView
                let item = NSMenuItem()
                item.view = sliderView
                menu.addItem(item)
            }
        }

        menu.addItem(.separator())

        let refreshItem = NSMenuItem(
            title: "Refresh Displays",
            action: #selector(refreshDisplays),
            keyEquivalent: "r"
        )
        refreshItem.target = self
        menu.addItem(refreshItem)

        let loginItem = NSMenuItem(
            title: "Launch at Login",
            action: #selector(toggleLaunchAtLogin(_:)),
            keyEquivalent: ""
        )
        loginItem.target = self
        loginItem.state = launchAtLoginManager.isEnabled ? .on : .off
        menu.addItem(loginItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit BrightKey",
            action: #selector(quitApp),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func openAccessibilitySettings() {
        accessibilityManager.openAccessibilitySettings()
    }

    @objc private func refreshDisplays() {
        onRefreshRequested()
    }

    @objc private func toggleLaunchAtLogin(_ sender: NSMenuItem) {
        let next = !launchAtLoginManager.isEnabled
        if launchAtLoginManager.setEnabled(next) {
            sender.state = next ? .on : .off
        }
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}

/// Embedded native slider row inside the Menu Bar dropdown.
private final class DisplaySliderMenuView: NSView {
    private let titleLabel = NSTextField(labelWithString: "")
    private let valueLabel = NSTextField(labelWithString: "")
    private let slider = NSSlider()
    private let onChange: (Double) -> Void

    init(display: ExternalDisplayState, onChange: @escaping (Double) -> Void) {
        self.onChange = onChange
        super.init(frame: NSRect(x: 0, y: 0, width: 248, height: 54))

        titleLabel.font = NSFont.systemFont(ofSize: 12, weight: .semibold)
        titleLabel.textColor = .labelColor
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.frame = NSRect(x: 14, y: 31, width: 142, height: 16)

        valueLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        valueLabel.textColor = .secondaryLabelColor
        valueLabel.alignment = .right
        valueLabel.frame = NSRect(x: 158, y: 31, width: 76, height: 16)

        slider.minValue = display.supportsDDC ? BrightnessCurve.subZeroMinimum : 0.0
        slider.maxValue = 1.0
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(sliderChanged(_:))
        slider.frame = NSRect(x: 14, y: 8, width: 220, height: 20)

        addSubview(titleLabel)
        addSubview(valueLabel)
        addSubview(slider)

        update(display: display)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(display: ExternalDisplayState) {
        titleLabel.stringValue = display.name
        slider.minValue = display.supportsDDC ? BrightnessCurve.subZeroMinimum : 0.0
        slider.doubleValue = display.level

        switch display.mode {
        case .ddc:
            valueLabel.stringValue = "\(display.displayPercentage)% · DDC"
        case .subZero:
            valueLabel.stringValue = "Sub-Zero"
        case .software:
            valueLabel.stringValue = "\(display.displayPercentage)% · SW"
        }
    }

    @objc private func sliderChanged(_ sender: NSSlider) {
        onChange(sender.doubleValue)
    }
}
