---
status: accepted
---

# Cursor-Based Target Display with Built-In Display Pass-Through

When multiple displays are connected, BrightKey targets the external display containing the mouse cursor; when only one external display is present on a desktop Mac, it always targets that display. If the cursor is on a MacBook's built-in display, BrightKey passes Brightness Key events untouched to macOS.

## Considered Options

- **Sync all external displays simultaneously**: Predictable, but prevents independent brightness control on dual-monitor setups.
- **Manual picker in Menu Bar**: Requires opening the menu to switch monitors.
- **Cursor-based Target Display with built-in pass-through**: Zero configuration on single-monitor desktop setups (e.g., Mac Mini) and intuitive on multi-monitor Macs and MacBooks.

## Consequences

- The global event tap must inspect cursor location and display type (`CGDisplayIsBuiltin`) before deciding whether to consume or pass through a Brightness Key event.
