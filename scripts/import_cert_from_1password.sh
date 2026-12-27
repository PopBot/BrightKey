#!/usr/bin/env bash
set -euo pipefail

VAULT="${1:-Personal}"
TMPDIR_CERT="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_CERT"' EXIT

echo "==> Fetching BrightKey Code Signing certificate from 1Password vault '$VAULT'..."
op document get "BrightKey Code Signing Certificate (.p12)" \
  --vault "$VAULT" \
  --output "$TMPDIR_CERT/BrightKeyCodeSigning.p12"

PASSPHRASE="$(op item get "BrightKey Code Signing Passphrase" --vault "$VAULT" --fields password --reveal)"

echo "==> Importing certificate into login keychain..."
security import "$TMPDIR_CERT/BrightKeyCodeSigning.p12" \
  -k "$HOME/Library/Keychains/login.keychain-db" \
  -P "$PASSPHRASE" \
  -T /usr/bin/codesign \
  -T /usr/bin/security >/dev/null

echo "==> Done! Available BrightKey signing identity:"
security find-identity -p codesigning | grep "BrightKey Code Signing" || true
