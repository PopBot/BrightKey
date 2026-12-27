import Foundation
import ServiceManagement

/// Manages BrightKey's login item registration via `SMAppService.mainApp` (macOS 13+),
/// keeping the in-app "Launch at Login" checkbox synchronized with System Settings → Login Items.
public final class LaunchAtLoginManager {
    public init() {}

    public var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    @discardableResult
    public func setEnabled(_ enabled: Bool) -> Bool {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
            return true
        } catch {
            NSLog("BrightKey: Failed to update Launch at Login (\(enabled)): \(error.localizedDescription)")
            return false
        }
    }
}
