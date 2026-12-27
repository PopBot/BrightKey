---
status: accepted
---

# Self-Signed Code Signing Certificate Stored in 1Password

BrightKey uses a free, locally generated self-signed Code Signing certificate—backed up with its passphrase in 1Password—rather than ad-hoc signing or a paid Apple Developer ID.

## Considered Options

- **Ad-hoc signing (`codesign -s -`)**: Zero certificate setup, but every rebuild changes the binary's CDHash, causing macOS TCC to invalidate Accessibility permission after every update.
- **Paid Apple Developer ID + notarization**: Eliminates Gatekeeper prompts on other Macs, but requires an ongoing paid Apple Developer membership.
- **Self-signed Code Signing certificate in 1Password**: Free, gives BrightKey a stable cryptographic identity across rebuilds so Accessibility permissions persist across updates, and is portable across machines via 1Password.

## Consequences

- First-time installation on another Apple Silicon Mac requires a one-time Gatekeeper bypass (right-click → Open or removing quarantine).
- Build scripts can import/reference the certificate consistently across developer machines using the 1Password CLI (`op`).
