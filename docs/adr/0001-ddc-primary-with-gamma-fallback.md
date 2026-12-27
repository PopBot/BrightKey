---
status: accepted
---

# DDC/CI Primary with Gamma Table Software Dimming Fallback

BrightKey uses DDC/CI Hardware Brightness as its primary control path, and falls back to macOS gamma table Software Dimming both when a Target Display does not respond to DDC/CI and when dimming below hardware 0% (Sub-Zero Dimming).

## Considered Options

- **Strictly DDC/CI only**: Simplest, but leaves users with no brightness control on docks or monitors that block DDC/CI, and stops at the monitor's hardware 0% floor.
- **Translucent black overlay window**: Works even when HDR/color profiles resist gamma tables, but introduces persistent borderless windows and window-server compositor overhead.
- **Gamma table adjustment (`CGSetDisplayTransferByTable`)**: Zero extra windows, negligible CPU/memory overhead, and macOS automatically restores gamma tables if the app exits.

## Consequences

- Brightness state must track a unified range across hardware luminance and software gamma (capped at a safe visibility floor so the display cannot be dimmed to pure black).
- BrightKey must reset modified gamma tables cleanly on quit and on display disconnect.
