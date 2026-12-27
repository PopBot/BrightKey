# BrightKey Documentation

Welcome to the **BrightKey** documentation. BrightKey is a minimal, native macOS 13+ Apple Silicon (`arm64`) Menu Bar utility for controlling external DisplayPort/USB-C monitors with standard macOS Brightness Keys via DDC/CI and gamma-based Software Dimming fallback.

## Guides & References

| Document | Description |
| --- | --- |
| [CONTEXT.md](../CONTEXT.md) | Canonical domain glossary and project terminology |
| [ARCHITECTURE.md](./ARCHITECTURE.md) | System design, module breakdown, event pipeline, and resource footprint |
| [DDC-CI.md](./DDC-CI.md) | Apple Silicon `IOAVService` DDC/CI protocol details, VCP `0x10`, and brightness curve |
| [TROUBLESHOOTING.md](./TROUBLESHOOTING.md) | Common fixes for Samsung monitors, Thunderbolt docks, Gatekeeper, and Accessibility |
| [RELEASING.md](./RELEASING.md) | Code signing with 1Password, building DMGs, and publishing GitHub Releases |

## Architecture Decision Records (ADRs)

| ADR | Decision |
| --- | --- |
| [0001-ddc-primary-with-gamma-fallback.md](./adr/0001-ddc-primary-with-gamma-fallback.md) | DDC/CI primary control with CoreGraphics gamma table Software Dimming fallback |
| [0002-self-signed-cert-in-1password.md](./adr/0002-self-signed-cert-in-1password.md) | Free self-signed Code Signing certificate backed up in 1Password |
| [0003-cursor-based-target-display.md](./adr/0003-cursor-based-target-display.md) | Cursor-based Target Display with built-in MacBook display pass-through |
