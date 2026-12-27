<p align="center">
  <img src="docs/assets/icon.png" width="128" height="128" alt="BrightKey Icon" />
</p>

<h1 align="center">BrightKey</h1>

<p align="center">
  <strong>Minimal native macOS Apple Silicon brightness control for external DisplayPort &amp; USB-C monitors via Apple Magic Keyboard.</strong>
</p>

<p align="center">
  <a href="https://github.com/PopBot/BrightKey/releases/latest">
    <img src="https://img.shields.io/github/v/release/PopBot/BrightKey?label=Download&color=F5B942" alt="Latest Release" />
  </a>
  <img src="https://img.shields.io/badge/macOS-13%2B%20Apple%20Silicon-1C233D" alt="macOS 13+ Apple Silicon" />
  <img src="https://img.shields.io/badge/Protocol-DDC%2FCI%20%2B%20Gamma-4A6CF7" alt="DDC/CI + Gamma" />
  <img src="https://img.shields.io/badge/Footprint-Pure%20Swift%20%2F%20AppKit-2EA043" alt="Pure Swift AppKit" />
</p>

---

**BrightKey** is an ultra-lightweight macOS Menu Bar utility built specifically for **Apple Silicon** (`arm64`) Macs—like an M2 Mac Mini connected through a Thunderbolt dock over DisplayPort to a 4K external monitor. Press your Apple Magic Keyboard brightness keys (wired over Lightning or wireless over Bluetooth) and BrightKey sends native **DDC/CI** luminance commands directly to your monitor, with seamless **Software Dimming** fallback and a native-style on-screen brightness indicator.

## Features

- **Direct Hardware Brightness (DDC/CI)**: Uses Apple Silicon's `IOAVService` I2C interface (`VCP 0x10` Luminance) with coalesced, non-blocking writes for smooth key-hold adjustments.
- **Software Dimming Fallback & Sub-Zero Dimming**: Automatically falls back to zero-window CoreGraphics gamma dimming if a monitor/dock doesn't pass DDC/CI, and dims seamlessly below hardware `0%` (capped at a safe 15% visibility floor) for dark-room use.
- **Smart Target Display**: Always targets your sole external monitor on desktop Macs (Mac Mini / Mac Studio), or targets the external monitor under your mouse cursor on multi-monitor setups—passing Brightness Keys untouched to macOS when your cursor is on a built-in MacBook screen.
- **Native-Style Brightness OSD**: Translucent 16-segment HUD overlay on the Target Display, supporting 16 coarse steps and 64 fine steps (`Option+Shift`).
- **Launch at Login**: Native `SMAppService.mainApp` integration synced directly with **System Settings → General → Login Items**.
- **Minimal System Footprint**: Pure Swift + AppKit (`LSUIElement`, no Dock icon, zero third-party dependencies, `0%` idle CPU, ~1.5 MB DMG).

---

## Installation

### Download from GitHub Releases (Recommended)

1. Download **`BrightKey.dmg`** from the [**Latest Release**](https://github.com/PopBot/BrightKey/releases/latest).
2. Open `BrightKey.dmg` and drag **BrightKey.app** into your **Applications** folder.
3. **First launch** (BrightKey is signed with a free personal certificate rather than a paid Apple Developer ID):
   - Right-click **BrightKey.app** in `/Applications` → click **Open** → click **Open**.
   - Or run once in Terminal:
     ```bash
     xattr -dr com.apple.quarantine /Applications/BrightKey.app
     open /Applications/BrightKey.app
     ```
4. **Grant Accessibility permission**:
   - On first launch, click **Open System Settings** in the onboarding prompt and enable **BrightKey** under **Privacy & Security → Accessibility**.
   - BrightKey activates automatically as soon as permission is granted—no restart required.
5. **Enable Launch at Login** (optional):
   - Click the BrightKey icon in the top Menu Bar and check **Launch at Login** (also manageable in **System Settings → General → Login Items**).

> **Samsung & External Monitor Tip**: Make sure **DDC/CI** is enabled in your monitor's on-screen menu (e.g., *System → DDC/CI → On* on Samsung 4K monitors), then click **Refresh Displays** (`⌘R`) in the BrightKey menu.

---

## Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| `F1` / `F2` *(Brightness Down / Up)* | Adjust brightness in **16 coarse steps** (6.25%) |
| `Option + Shift + F1 / F2` | Adjust brightness in **64 fine steps** (~1.56%) |
| `F14` / `F15` *(Full-size Apple keyboards)* | Adjust brightness Down / Up |
| Brightness Down past `0%` | Enter **Sub-Zero Dimming** (gamma dim below hardware 0%) |

---

## Building from Source

Requires **macOS 13+** on **Apple Silicon** and Xcode / Swift 5.9+.

```bash
# Run unit tests
swift test

# Build & sign dist/BrightKey.app
./scripts/build_app.sh

# Package installable dist/BrightKey.dmg
./scripts/build_dmg.sh
```

To restore the personal self-signed certificate from 1Password on another Mac before building:

```bash
./scripts/import_cert_from_1password.sh Personal
```

---

## Documentation

Full documentation lives in [`docs/`](./docs/README.md):

- [Domain Glossary (`CONTEXT.md`)](./CONTEXT.md)
- [Architecture](./docs/ARCHITECTURE.md)
- [DDC/CI & Brightness Model](./docs/DDC-CI.md)
- [Troubleshooting](./docs/TROUBLESHOOTING.md)
- [Releasing & Code Signing](./docs/RELEASING.md)
- [Architecture Decision Records (`docs/adr/`)](./docs/adr/)
