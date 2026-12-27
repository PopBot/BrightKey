import Foundation

/// Pure brightness math for BrightKey's unified brightness model:
/// - DDC-capable displays: `0.0...1.0` controls Hardware Brightness (DDC/CI VCP 0x10),
///   and `[-subZeroRange, 0.0)` smoothly applies Sub-Zero Software Dimming via gamma tables.
/// - Non-DDC displays: `0.0...1.0` controls Software Dimming via gamma tables.
public enum BrightnessCurve {
    /// Standard macOS coarse step size (16 steps across 0..100%).
    public static let coarseStep: Double = 1.0 / 16.0

    /// Standard macOS fine step size (64 steps across 0..100%, Option+Shift).
    public static let fineStep: Double = 1.0 / 64.0

    /// Four coarse steps (25%) of Sub-Zero Dimming below hardware 0% on DDC displays.
    public static let subZeroMinimum: Double = -0.25

    /// Minimum gamma multiplier (15% luminance floor) so a display can never go pitch black.
    public static let minimumGammaFactor: Double = 0.15

    public struct Output: Equatable, Sendable {
        /// Hardware luminance in `0.0...1.0` (nil when using software-only display).
        public let hardwareNormalized: Double?
        /// Gamma table multiplier in `[minimumGammaFactor, 1.0]`. `1.0` means untouched gamma.
        public let gammaFactor: Double
        /// True if currently in Sub-Zero Dimming on a DDC display.
        public let isSubZero: Bool
    }

    /// Clamps a brightness level to the valid range for the given display capability.
    public static func clamp(_ level: Double, supportsDDC: Bool) -> Double {
        let lower = supportsDDC ? subZeroMinimum : 0.0
        return min(max(level, lower), 1.0)
    }

    /// Steps a brightness level up or down by one coarse or fine increment, snapping cleanly to the grid.
    public static func step(
        from current: Double,
        direction: Int,
        fine: Bool,
        supportsDDC: Bool
    ) -> Double {
        let delta = (fine ? fineStep : coarseStep) * Double(direction >= 0 ? 1 : -1)
        let raw = current + delta
        let grid = fine ? fineStep : coarseStep
        let snapped = (raw / grid).rounded() * grid
        return clamp(snapped, supportsDDC: supportsDDC)
    }

    /// Maps a unified brightness level to hardware luminance and gamma multiplier.
    public static func resolve(level: Double, supportsDDC: Bool) -> Output {
        let clamped = clamp(level, supportsDDC: supportsDDC)
        if supportsDDC {
            if clamped >= 0.0 {
                return Output(
                    hardwareNormalized: clamped,
                    gammaFactor: 1.0,
                    isSubZero: false
                )
            } else {
                // Map [subZeroMinimum, 0.0) -> [minimumGammaFactor, 1.0)
                let fraction = (clamped - subZeroMinimum) / (0.0 - subZeroMinimum)
                let gamma = minimumGammaFactor + fraction * (1.0 - minimumGammaFactor)
                return Output(
                    hardwareNormalized: 0.0,
                    gammaFactor: gamma,
                    isSubZero: true
                )
            }
        } else {
            // Software-only display: map [0.0, 1.0] -> [minimumGammaFactor, 1.0]
            let gamma = minimumGammaFactor + clamped * (1.0 - minimumGammaFactor)
            return Output(
                hardwareNormalized: nil,
                gammaFactor: gamma,
                isSubZero: false
            )
        }
    }

    /// Converts a normalized hardware value `0.0...1.0` into an integer VCP value `0...maxVCP`.
    public static func hardwareVCPValue(normalized: Double, maxVCP: UInt16) -> UInt16 {
        let clamped = min(max(normalized, 0.0), 1.0)
        return UInt16((clamped * Double(maxVCP)).rounded())
    }
}
