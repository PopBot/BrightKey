# BrightKey

A minimal native macOS Apple Silicon menu bar utility that lets standard macOS brightness keys control external displays via DDC/CI, with gamma-based software dimming fallback.

## Language

**Menu Bar Item**:
The persistent monochrome icon and native dropdown menu in the macOS top menu bar representing the running BrightKey process.
_Avoid_: Toolbar icon, tray icon, status bar widget

**Target Display**:
The single external display currently selected to receive brightness changes—determined by cursor position when multiple external displays are connected, or automatically chosen when only one external display is present. Built-in Mac displays are never a Target Display.
_Avoid_: Active monitor, current screen

**Hardware Brightness**:
Luminance adjustment sent directly to a Target Display's firmware over DisplayPort/USB-C using DDC/CI.
_Avoid_: Native brightness, monitor brightness

**Software Dimming**:
Display-level brightness reduction applied via macOS gamma tables when Hardware Brightness is unavailable on a Target Display or when dimming below hardware 0% (Sub-Zero Dimming).
_Avoid_: Gamma hack, dark overlay

**Sub-Zero Dimming**:
Software Dimming applied seamlessly below a DDC-capable display's hardware 0% floor for dark-room viewing, bounded above a safe minimum visibility floor so the screen cannot become completely black.
_Avoid_: Extra dim, negative brightness

**Brightness OSD**:
The transient, native-style 16-segment on-screen brightness indicator shown on the Target Display when brightness changes.
_Avoid_: HUD, popup, toast

**Brightness Key**:
Any standard macOS keyboard brightness key input (such as F1/F2 or F14/F15, wired or wireless) that triggers a brightness step—16 coarse steps normally, or 64 fine steps with `Option+Shift`.
_Avoid_: Magic Keyboard key, media button
