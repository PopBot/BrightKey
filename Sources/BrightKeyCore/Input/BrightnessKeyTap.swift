import AppKit
import CoreGraphics
import Foundation

/// Global CGEventTap that intercepts standard macOS Brightness Keys:
/// - Media brightness keys (`NX_KEYTYPE_BRIGHTNESS_UP` / `NX_KEYTYPE_BRIGHTNESS_DOWN`, i.e. F1/F2 on Magic Keyboard)
/// - Full-size keyboard brightness keys (`F14` / `F15`)
/// - `Option+Shift` modifier for fine 64-step adjustments
///
/// Returns `true` from `onBrightnessKey` to consume the event (external Target Display),
/// or `false` to pass it through untouched to macOS (e.g. built-in MacBook display).
public final class BrightnessKeyTap {
    public typealias Handler = (_ direction: Int, _ fine: Bool) -> Bool

    private static let nxKeyTypeBrightnessUp: Int32 = 2
    private static let nxKeyTypeBrightnessDown: Int32 = 3
    private static let keyCodeF14: Int64 = 107
    private static let keyCodeF15: Int64 = 113

    private let handler: Handler
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    public init(handler: @escaping Handler) {
        self.handler = handler
    }

    public var isRunning: Bool {
        eventTap != nil
    }

    /// Starts the global event tap. Returns `true` if successfully installed.
    @discardableResult
    public func start() -> Bool {
        if eventTap != nil { return true }

        // Listen for NSSystemDefined (14) media keys + regular keyDown (for F14/F15)
        let systemDefinedMask = CGEventMask(1 << 14)
        let keyDownMask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        let eventMask = systemDefinedMask | keyDownMask

        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: { _, type, event, refcon in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let instance = Unmanaged<BrightnessKeyTap>.fromOpaque(refcon).takeUnretainedValue()
                return instance.handleEvent(type: type, event: event)
            },
            userInfo: userInfo
        ) else {
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.eventTap = tap
        self.runLoopSource = source
        return true
    }

    public func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
    }

    private func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        // Handle F14 (brightness down) / F15 (brightness up) on full-size Apple keyboards
        if type == .keyDown {
            let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
            let direction: Int?
            if keyCode == Self.keyCodeF14 {
                direction = -1
            } else if keyCode == Self.keyCodeF15 {
                direction = 1
            } else {
                direction = nil
            }

            if let direction {
                let flags = event.flags
                // Ignore if Command or Control is held (avoid colliding with app shortcuts)
                if flags.contains(.maskCommand) || flags.contains(.maskControl) {
                    return Unmanaged.passUnretained(event)
                }
                let fine = flags.contains(.maskAlternate) && flags.contains(.maskShift)
                if handler(direction, fine) {
                    return nil
                }
            }
            return Unmanaged.passUnretained(event)
        }

        // Handle NSSystemDefined (raw value 14) media brightness keys (F1/F2 on Apple Magic Keyboard)
        if type.rawValue == 14, let nsEvent = NSEvent(cgEvent: event), nsEvent.subtype.rawValue == 8 {
            let data1 = nsEvent.data1
            let keyCode = Int32((data1 & 0xFFFF_0000) >> 16)
            let keyFlags = data1 & 0x0000_FFFF
            let keyState = (keyFlags & 0xFF00) >> 8
            let isKeyDown = (keyState == 0x0A)

            let direction: Int?
            if keyCode == Self.nxKeyTypeBrightnessUp {
                direction = 1
            } else if keyCode == Self.nxKeyTypeBrightnessDown {
                direction = -1
            } else {
                direction = nil
            }

            if let direction {
                let flags = event.flags
                let fine = flags.contains(.maskAlternate) && flags.contains(.maskShift)
                if isKeyDown {
                    if handler(direction, fine) {
                        return nil
                    }
                } else {
                    // Consume matching key-up when an external display is targeted so macOS doesn't flash a no-op HUD
                    if handler(0, fine) {
                        return nil
                    }
                }
            }
        }

        return Unmanaged.passUnretained(event)
    }

    deinit {
        stop()
    }
}
