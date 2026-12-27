# Troubleshooting

## Monitor Shows `SW` (Software) Instead of `DDC`

1. **Enable DDC/CI on your monitor**:
   - On **Samsung** monitors: open the physical monitor menu → **System** → **DDC/CI** → **On**.
   - Click the BrightKey Menu Bar icon → **Refresh Displays** (`⌘R`).
2. **Check dock/cable path**:
   - DisplayPort over Thunderbolt/USB-C docks generally supports DDC/CI cleanly on Apple Silicon.
   - Some passive HDMI adapters or older KVM switches strip the I2C/AUX channel. If your dock blocks DDC/CI, BrightKey automatically keeps working via **Software Dimming**.
3. **After waking from sleep**:
   - Some Thunderbolt docks take 2–3 seconds to re-train DisplayPort links. If brightness feels out of sync immediately after wake, click **Refresh Displays** in the Menu Bar menu.

## Brightness Keys Don't Respond

1. Open **System Settings → Privacy & Security → Accessibility**.
2. Ensure **BrightKey** is listed and toggled **On**.
3. If you recently replaced `BrightKey.app` with an ad-hoc build (different signing identity), remove the old entry with the `−` button, re-add `/Applications/BrightKey.app`, and toggle it **On**.
4. Note: On a **MacBook**, if your mouse cursor is currently on the built-in Retina display, BrightKey intentionally passes Brightness Keys to macOS to control the laptop screen. Move your cursor onto your external monitor to control it.

## macOS Says "BrightKey Can't Be Opened" (Gatekeeper)

Because BrightKey is signed with a free self-signed certificate rather than a paid Apple Developer ID:

- **Option 1 (GUI)**: Right-click **BrightKey.app** in `/Applications` → click **Open** → click **Open** in the confirmation dialog.
- **Option 2 (Terminal)**:
  ```bash
  xattr -dr com.apple.quarantine /Applications/BrightKey.app
  open /Applications/BrightKey.app
  ```

## Launch at Login Doesn't Work

Make sure **BrightKey.app** is installed inside `/Applications` before toggling **Launch at Login** (macOS `SMAppService` requires the app bundle to live in a stable location outside a mounted DMG).
