import CoreGraphics
import Foundation

/// Applies lightweight, zero-window Software Dimming via CoreGraphics display gamma tables.
/// Automatically restores original gamma tables when brightness returns to hardware range,
/// when a display disconnects, or when BrightKey quits.
public final class GammaController {
    private let lock = NSLock()
    private var modifiedDisplays = Set<CGDirectDisplayID>()
    private static let tableSize = 256

    public init() {}

    /// Applies a linear luminance scale factor in `[BrightnessCurve.minimumGammaFactor, 1.0]` to the display.
    /// Passing `>= 0.999` restores the display's standard ColorSync gamma curve.
    public func apply(factor: Double, to displayID: CGDirectDisplayID) {
        let clamped = min(max(factor, BrightnessCurve.minimumGammaFactor), 1.0)

        if clamped >= 0.999 {
            restore(displayID: displayID)
            return
        }

        var red = [CGGammaValue](repeating: 0, count: Self.tableSize)
        var green = [CGGammaValue](repeating: 0, count: Self.tableSize)
        var blue = [CGGammaValue](repeating: 0, count: Self.tableSize)

        let denom = Double(Self.tableSize - 1)
        for i in 0..<Self.tableSize {
            let value = CGGammaValue((Double(i) / denom) * clamped)
            red[i] = value
            green[i] = value
            blue[i] = value
        }

        let err = CGSetDisplayTransferByTable(displayID, UInt32(Self.tableSize), &red, &green, &blue)
        if err == .success {
            lock.lock()
            modifiedDisplays.insert(displayID)
            lock.unlock()
        }
    }

    /// Restores a single display back to its default ColorSync gamma table if modified.
    public func restore(displayID: CGDirectDisplayID) {
        lock.lock()
        let wasModified = modifiedDisplays.remove(displayID) != nil
        lock.unlock()

        guard wasModified else { return }

        var identity = [CGGammaValue](repeating: 0, count: Self.tableSize)
        let denom = Double(Self.tableSize - 1)
        for i in 0..<Self.tableSize {
            identity[i] = CGGammaValue(Double(i) / denom)
        }
        CGSetDisplayTransferByTable(displayID, UInt32(Self.tableSize), &identity, &identity, &identity)
    }

    /// Restores all displays modified by BrightKey back to their system ColorSync settings.
    public func restoreAll() {
        lock.lock()
        let hadAny = !modifiedDisplays.isEmpty
        modifiedDisplays.removeAll()
        lock.unlock()

        if hadAny {
            CGDisplayRestoreColorSyncSettings()
        }
    }
}
