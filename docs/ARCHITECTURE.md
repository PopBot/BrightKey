# Architecture

BrightKey is engineered as a lightweight, dependency-free **Swift + AppKit** macOS accessory app (`LSUIElement = true`) targeting **macOS 13+ on Apple Silicon (`arm64`)**.

## High-Level Data Flow

```mermaid
flowchart LR
    K["Magic Keyboard\n(Brightness Keys)"] --> T["BrightnessKeyTap\n(CGEventTap)"]
    T -->|"Cursor on Built-In"| OS["macOS Native\nPass-Through"]
    T -->|"Cursor on External\n(or Sole External)"| DM["DisplayManager"]
    DM -->|"Level >= 0.0\n(DDC-capable)"| DDC["DDCController\n(IOAVService I2C)"]
    DM -->|"Sub-Zero or\nNon-DDC Display"| GAMMA["GammaController\n(CGSetDisplayTransferByTable)"]
    DM --> OSD["BrightnessOSD\n(16-Segment HUD)"]
    DM --> MENU["MenuBarController\n(NSStatusItem + Slider)"]
```

## Module Layout

- **`Sources/CIOAVService/`**: Minimal C bridge (`IOAVServiceBridge.h` / `.c`) that dynamically resolves Apple Silicon's `IOAVService` I2C symbols from `IOKit.framework` via `dlsym`.
- **`Sources/BrightKeyCore/Display/`**:
  - `DDCProtocol.swift`: Pure DDC/CI VCP `0x10` packet encoder, XOR checksum generator, and reply parser.
  - `DDCController.swift`: Discovers external `DCPAVServiceProxy` nodes in IOKit, matches them to `CGDirectDisplayID`s, and performs coalesced, non-blocking I2C reads/writes on a serial background queue.
  - `GammaController.swift`: Applies and cleanly restores CoreGraphics display gamma tables for Software Dimming and Sub-Zero Dimming.
  - `BrightnessCurve.swift`: Pure unified brightness math (16 coarse steps, 64 fine steps, Sub-Zero curve, 15% safety floor).
  - `DisplayManager.swift`: Coordinates display discovery, cursor-based Target Display selection, startup/wake/hotplug synchronization, and brightness persistence.
- **`Sources/BrightKeyCore/Input/`**:
  - `BrightnessKeyTap.swift`: Global `CGEventTap` intercepting `NX_KEYTYPE_BRIGHTNESS_UP/DOWN` (`F1`/`F2`) and `F14`/`F15`, plus `Option+Shift` fine steps.
  - `AccessibilityManager.swift`: Checks `AXIsProcessTrusted()`, presents a one-click onboarding alert on first run, and polls lightly only while untrusted so BrightKey activates immediately when permission is granted.
- **`Sources/BrightKeyCore/UI/`**:
  - `MenuBarIcon.swift`: Native 18×18pt monochrome vector template icon (`isTemplate = true`).
  - `MenuBarController.swift`: Native `NSMenu` with embedded `NSSlider` per external display, Refresh Displays, Launch at Login, and Quit.
  - `BrightnessOSD.swift`: Non-activating `.hudWindow` panel rendered on the Target Display with automatic fade-out.
  - `LaunchAtLoginManager.swift`: Syncs with macOS **System Settings → General → Login Items** via `SMAppService.mainApp`.
- **`Sources/BrightKey/`**: Executable entry point (`main.swift`, `AppDelegate.swift`) wiring display hotplug (`CGDisplayRegisterReconfigurationCallback`) and system wake (`NSWorkspace.didWakeNotification`) events.

## Resource Footprint

- **Idle CPU**: `0.0%` (strictly event-driven — no polling loops once Accessibility permission is granted).
- **Memory**: Pure AppKit with no Electron, WebKit, or SwiftUI runtime overhead (~15–25 MB RSS).
- **Zero Background Windows**: The Brightness OSD is hidden (`orderOut`) when inactive, and Software Dimming uses CoreGraphics gamma tables rather than overlay windows.
