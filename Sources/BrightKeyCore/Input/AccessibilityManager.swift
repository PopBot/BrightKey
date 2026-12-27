import AppKit
import ApplicationServices
import Foundation

/// Manages macOS Accessibility permission needed by `BrightnessKeyTap`,
/// including a one-click onboarding alert and automatic activation once granted.
public final class AccessibilityManager {
    public var onPermissionGranted: (() -> Void)?

    private var pollTimer: Timer?
    private var hasShownAlert = false

    public init() {}

    public var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    /// Checks Accessibility trust; if untrusted, shows a concise onboarding alert once
    /// and starts lightweight polling so BrightKey activates immediately when granted.
    public func ensurePermission(promptIfNeeded: Bool) {
        if isTrusted {
            stopPolling()
            onPermissionGranted?()
            return
        }

        if promptIfNeeded && !hasShownAlert {
            hasShownAlert = true
            presentOnboardingAlert()
        }
        startPolling()
    }

    /// Opens System Settings directly to Privacy & Security → Accessibility.
    public func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    private func presentOnboardingAlert() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.alertStyle = .informational
            alert.messageText = "Enable Accessibility for BrightKey"
            alert.informativeText = "BrightKey needs Accessibility permission to listen for your Apple Magic Keyboard brightness keys. Once enabled in System Settings, BrightKey activates automatically—no restart required."
            alert.addButton(withTitle: "Open System Settings")
            alert.addButton(withTitle: "Later")

            let response = alert.runModal()
            if response == .alertFirstButtonReturn {
                self.openAccessibilitySettings()
            }
        }
    }

    private func startPolling() {
        guard pollTimer == nil else { return }
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.isTrusted {
                self.stopPolling()
                self.onPermissionGranted?()
            }
        }
    }

    public func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    deinit {
        stopPolling()
    }
}
