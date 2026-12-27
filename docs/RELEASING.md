# Releasing & Code Signing

BrightKey supports two release paths: **automated GitHub Actions releases** on tag push and **local signed releases** using your personal `BrightKey Code Signing` certificate.

## Local Signed Release (Recommended for Personal Cert)

```bash
./scripts/publish_release.sh v1.0.0
```

This script:
1. Runs `swift test`.
2. Builds `arm64` release `dist/BrightKey.app`, signs it with your `BrightKey Code Signing` certificate, and packages `dist/BrightKey.dmg` + `dist/BrightKey.dmg.sha256`.
3. Creates and pushes the annotated git tag `v1.0.0`.
4. Publishes a GitHub Release with `BrightKey.dmg` and its SHA-256 checksum attached.

## Automated GitHub Actions Release

Pushing any `v*` tag (or triggering **Actions → Release BrightKey → Run workflow**) runs `.github/workflows/release.yml` on `macos-15` (Apple Silicon), executes `swift test`, builds `BrightKey.dmg`, and publishes the GitHub Release automatically.

### Optional: Use Your Self-Signed Cert in GitHub Actions

To have GitHub Actions sign releases with the exact same `BrightKey Code Signing` identity (so users keep Accessibility permissions across CI releases), add two repository secrets under **Settings → Secrets and variables → Actions**:

- `SIGNING_CERT_P12_BASE64`: Base64-encoded `BrightKeyCodeSigning.p12` from your 1Password `Personal` vault.
- `SIGNING_CERT_PASSPHRASE`: The passphrase from `BrightKey Code Signing Passphrase` in your 1Password `Personal` vault.

If those secrets are not set, the workflow automatically falls back to ad-hoc signing.

## Restoring the Signing Certificate on Another Mac

```bash
./scripts/import_cert_from_1password.sh Personal
```
