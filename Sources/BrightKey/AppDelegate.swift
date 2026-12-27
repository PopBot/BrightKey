import AppKit
import BrightKeyCore
import CoreGraphics

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let displayManager = DisplayManager()
    private let accessibilityManager = AccessibilityManager()
    private let launchAtLoginManager = LaunchAtLoginManager()
    private let osd = BrightnessOSD()

    private var menuBarController: MenuBarController?
    private var keyTap: BrightnessKeyTap?
    private var wakeWorkItem: DispatchWorkItem?
    private var reconfigureWorkItem: DispatchWorkItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Accessory policy: Menu Bar only, zero Dock icon
        NSApp.setActivationPolicy(.accessory)

        menuBarController = MenuBarController(
            displayManager: displayManager,
            accessibilityManager: accessibilityManager,
            launchAtLoginManager: launchAtLoginManager,
            onRefreshRequested: { [weak self] in
                self?.displayManager.refreshDisplays()
            }
        )

        displayManager.onDisplaysChanged = { [weak self] in
            self?.menuBarController?.syncVisibleSliders()
        }

        keyTap = BrightnessKeyTap { [weak self] direction, fine in
            guard let self else { return false }
            if direction == 0 {
                // Key-up event: consume only if an external Target Display is currently targeted
                return self.displayManager.targetDisplayForBrightnessKey() != nil
            }
            guard let updated = self.displayManager.stepBrightness(direction: direction, fine: fine) else {
                return false
            }
            self.osd.show(for: updated)
            return true
        }

        accessibilityManager.onPermissionGranted = { [weak self] in
            self?.keyTap?.start()
        }

        // Discover displays & sync initial DDC brightness
        displayManager.refreshDisplays()

        // Register for DisplayPort hotplug & system wake events
        registerDisplayCallbacks()
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleSystemWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )

        // Start event tap (or show one-click Accessibility onboarding if needed)
        accessibilityManager.ensurePermission(promptIfNeeded: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        keyTap?.stop()
        accessibilityManager.stopPolling()
        unregisterDisplayCallbacks()
        displayManager.shutdown()
    }

    @objc private func handleSystemWake() {
        // Give Thunderbolt dock & DisplayPort link training ~1.5s to settle before DDC sync
        wakeWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.displayManager.refreshDisplays()
        }
        wakeWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
    }

    private func scheduleReconfigureRefresh() {
        reconfigureWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.displayManager.refreshDisplays()
        }
        reconfigureWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }

    private func registerDisplayCallbacks() {
        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        CGDisplayRegisterReconfigurationCallback(Self.displayReconfigurationCallback, userInfo)
    }

    private func unregisterDisplayCallbacks() {
        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        CGDisplayRemoveReconfigurationCallback(Self.displayReconfigurationCallback, userInfo)
    }

    private static let displayReconfigurationCallback: CGDisplayReconfigurationCallBack = { _, flags, userInfo in
        // Ignore the pre-change begin notification; refresh after configuration completes
        guard !flags.contains(.beginConfigurationFlag), let userInfo else { return }
        let delegate = Unmanaged<AppDelegate>.fromOpaque(userInfo).takeUnretainedValue()
        DispatchQueue.main.async {
            delegate.scheduleReconfigureRefresh()
        }
    }
}
