import Foundation

/// Lightweight `UserDefaults` persistence for per-display brightness levels.
public final class PreferencesStore {
    private let defaults: UserDefaults
    private let brightnessPrefix = "com.brightkey.brightness."

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func savedBrightness(forDisplayKey key: String) -> Double? {
        let fullKey = brightnessPrefix + key
        guard defaults.object(forKey: fullKey) != nil else { return nil }
        return defaults.double(forKey: fullKey)
    }

    public func saveBrightness(_ level: Double, forDisplayKey key: String) {
        defaults.set(level, forKey: brightnessPrefix + key)
    }
}
