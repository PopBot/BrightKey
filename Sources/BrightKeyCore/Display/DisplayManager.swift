import AppKit
import CoreGraphics
import Foundation

public enum BrightnessMode: Equatable, Sendable {
    case ddc
    case subZero
    case software
}

public struct ExternalDisplayState: Equatable, Sendable {
    public let id: CGDirectDisplayID
    public let persistentKey: String
    public let name: String
    public let supportsDDC: Bool
    public let maxVCPValue: UInt16
    public let level: Double
    public let mode: BrightnessMode

    /// User-facing percentage (0...100 for normal range, negative for Sub-Zero Dimming).
    public var displayPercentage: Int {
        Int((level * 100.0).rounded())
    }
}

/// Manages external display discovery, Target Display selection, DDC/CI + Gamma brightness control,
/// and startup/wake/hotplug synchronization.
public final class DisplayManager: @unchecked Sendable {
    public var onDisplaysChanged: (() -> Void)?

    private let ddcController: DDCController
    private let gammaController: GammaController
    private let preferences: PreferencesStore

    private var ddcHandles: [CGDirectDisplayID: DDCDisplayHandle] = [:]
    private var states: [CGDirectDisplayID: ExternalDisplayState] = [:]
    private var orderedExternalIDs: [CGDirectDisplayID] = []

    public init(
        ddcController: DDCController = DDCController(),
        gammaController: GammaController = GammaController(),
        preferences: PreferencesStore = PreferencesStore()
    ) {
        self.ddcController = ddcController
        self.gammaController = gammaController
        self.preferences = preferences
    }

    /// Re-enumerates connected external displays, matches DDC/CI services, and syncs initial brightness.
    public func refreshDisplays() {
        let onlineIDs = Self.onlineDisplayIDs()
        let externalIDs = onlineIDs.filter { CGDisplayIsBuiltin($0) == 0 }

        // Clean up gamma on any disconnected displays
        let removedIDs = Set(states.keys).subtracting(externalIDs)
        for removed in removedIDs {
            gammaController.restore(displayID: removed)
            states.removeValue(forKey: removed)
            ddcHandles.removeValue(forKey: removed)
        }

        orderedExternalIDs = externalIDs
        let discoveredHandles = ddcController.discoverServices(for: externalIDs)
        ddcHandles = discoveredHandles

        for displayID in externalIDs {
            let handle = discoveredHandles[displayID]
            let persistentKey = Self.persistentKey(for: displayID)
            let name = Self.displayName(for: displayID, fallback: handle?.productName)
            let supportsDDC = (handle != nil)
            let fallbackLevel = BrightnessCurve.clamp(
                preferences.savedBrightness(forDisplayKey: persistentKey) ?? 0.5,
                supportsDDC: supportsDDC
            )

            let existing = states[displayID]
            let initialLevel = existing?.level ?? fallbackLevel
            let initialMax = existing?.maxVCPValue ?? 100
            let output = BrightnessCurve.resolve(level: initialLevel, supportsDDC: supportsDDC)
            let mode: BrightnessMode = supportsDDC ? (output.isSubZero ? .subZero : .ddc) : .software

            states[displayID] = ExternalDisplayState(
                id: displayID,
                persistentKey: persistentKey,
                name: name,
                supportsDDC: supportsDDC,
                maxVCPValue: initialMax,
                level: initialLevel,
                mode: mode
            )

            // Sync from monitor via DDC/CI read on launch/reconnect/wake; fall back to saved value if read fails
            if let handle {
                ddcController.readBrightness(handle: handle) { [weak self] readResult in
                    DispatchQueue.main.async {
                        guard let self, let currentState = self.states[displayID] else { return }
                        if let readResult {
                            let syncedLevel = readResult.normalized
                            self.states[displayID] = ExternalDisplayState(
                                id: displayID,
                                persistentKey: currentState.persistentKey,
                                name: currentState.name,
                                supportsDDC: true,
                                maxVCPValue: readResult.maxValue,
                                level: syncedLevel,
                                mode: .ddc
                            )
                            self.preferences.saveBrightness(syncedLevel, forDisplayKey: currentState.persistentKey)
                            self.gammaController.restore(displayID: displayID)
                            self.onDisplaysChanged?()
                        } else {
                            // DDC read failed: keep saved/default level and preserve DDC write capability
                            self.onDisplaysChanged?()
                        }
                    }
                }
            } else {
                // Non-DDC display: apply saved software gamma level
                gammaController.apply(factor: output.gammaFactor, to: displayID)
            }
        }

        onDisplaysChanged?()
    }

    /// Returns all currently connected external displays.
    public var externalDisplays: [ExternalDisplayState] {
        orderedExternalIDs.compactMap { states[$0] }
    }

    /// Resolves the current Target Display per ADR-0003:
    /// - If cursor is on a built-in Mac display, returns `nil` (so Brightness Keys pass through to macOS).
    /// - If only one external display is connected and there is no built-in display (e.g. Mac Mini), always returns it.
    /// - Otherwise returns the external display containing the mouse cursor (falling back to the first external display).
    public func targetDisplayForBrightnessKey() -> ExternalDisplayState? {
        guard !orderedExternalIDs.isEmpty else { return nil }

        let hasBuiltIn = Self.onlineDisplayIDs().contains { CGDisplayIsBuiltin($0) != 0 }
        if !hasBuiltIn, orderedExternalIDs.count == 1 {
            return states[orderedExternalIDs[0]]
        }

        if let cursorDisplay = Self.displayIDContainingCursor() {
            if CGDisplayIsBuiltin(cursorDisplay) != 0 {
                // Pass through to macOS native brightness control on built-in display
                return nil
            }
            if let state = states[cursorDisplay] {
                return state
            }
        }

        return orderedExternalIDs.first.flatMap { states[$0] }
    }

    /// Returns the display to show in the Menu Bar (active cursor external display, or first external display).
    public func primaryDisplayForMenu() -> ExternalDisplayState? {
        if let cursorDisplay = Self.displayIDContainingCursor(), let state = states[cursorDisplay] {
            return state
        }
        return orderedExternalIDs.first.flatMap { states[$0] }
    }

    /// Steps the Target Display's brightness up (+1) or down (-1). Returns the updated state if changed.
    @discardableResult
    public func stepBrightness(direction: Int, fine: Bool) -> ExternalDisplayState? {
        guard let target = targetDisplayForBrightnessKey() else { return nil }
        let nextLevel = BrightnessCurve.step(
            from: target.level,
            direction: direction,
            fine: fine,
            supportsDDC: target.supportsDDC
        )
        return setBrightness(nextLevel, for: target.id)
    }

    /// Sets the brightness of a specific external display to `level` and dispatches hardware DDC/CI + gamma updates.
    @discardableResult
    public func setBrightness(_ level: Double, for displayID: CGDirectDisplayID) -> ExternalDisplayState? {
        guard let current = states[displayID] else { return nil }

        let clamped = BrightnessCurve.clamp(level, supportsDDC: current.supportsDDC)
        let output = BrightnessCurve.resolve(level: clamped, supportsDDC: current.supportsDDC)
        let mode: BrightnessMode = current.supportsDDC ? (output.isSubZero ? .subZero : .ddc) : .software

        let updated = ExternalDisplayState(
            id: current.id,
            persistentKey: current.persistentKey,
            name: current.name,
            supportsDDC: current.supportsDDC,
            maxVCPValue: current.maxVCPValue,
            level: clamped,
            mode: mode
        )
        states[displayID] = updated
        preferences.saveBrightness(clamped, forDisplayKey: current.persistentKey)

        if let hwNorm = output.hardwareNormalized, let handle = ddcHandles[displayID] {
            let vcpValue = BrightnessCurve.hardwareVCPValue(normalized: hwNorm, maxVCP: updated.maxVCPValue)
            ddcController.writeBrightness(displayID: displayID, handle: handle, vcpValue: vcpValue)
        }

        gammaController.apply(factor: output.gammaFactor, to: displayID)
        onDisplaysChanged?()
        return updated
    }

    /// Restores any modified gamma tables cleanly before exit.
    public func shutdown() {
        gammaController.restoreAll()
    }

    // MARK: - CoreGraphics Display Helpers

    private static func onlineDisplayIDs() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else {
            return []
        }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &ids, &count) == .success else {
            return []
        }
        return Array(ids.prefix(Int(count)))
    }

    private static func displayIDContainingCursor() -> CGDirectDisplayID? {
        let mouseLocation = NSEvent.mouseLocation
        for screen in NSScreen.screens {
            if NSMouseInRect(mouseLocation, screen.frame, false),
               let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
                return CGDirectDisplayID(number.uint32Value)
            }
        }
        return nil
    }

    private static func persistentKey(for displayID: CGDirectDisplayID) -> String {
        let vendor = CGDisplayVendorNumber(displayID)
        let model = CGDisplayModelNumber(displayID)
        let serial = CGDisplaySerialNumber(displayID)
        return "\(vendor)-\(model)-\(serial)"
    }

    private static func displayName(for displayID: CGDirectDisplayID, fallback: String?) -> String {
        for screen in NSScreen.screens {
            if let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
               CGDirectDisplayID(number.uint32Value) == displayID {
                let localized = screen.localizedName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !localized.isEmpty {
                    return localized
                }
            }
        }
        if let fallback, !fallback.isEmpty {
            return fallback
        }
        return "External Display"
    }
}
