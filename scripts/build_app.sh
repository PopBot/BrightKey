#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

APP_NAME="BrightKey"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
CERT_NAME="${BRIGHTKEY_SIGN_IDENTITY:-BrightKey Code Signing}"

echo "==> Generating AppIcon.icns..."
swift "$ROOT_DIR/scripts/generate_icon.swift" "$ROOT_DIR/Resources/AppIcon.icns"

echo "==> Building $APP_NAME (arm64 release)..."
swift build -c release --arch arm64
BIN_PATH="$(swift build -c release --arch arm64 --show-bin-path)/$APP_NAME"

echo "==> Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
cp "$ROOT_DIR/Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

echo "==> Signing $APP_BUNDLE..."
SIGN_HASH=$(security find-identity -p codesigning | awk -v name="$CERT_NAME" '$0 ~ name {print $2; exit}')
if [[ -n "$SIGN_HASH" ]]; then
  echo "Using certificate: $CERT_NAME ($SIGN_HASH)"
  codesign --force --deep --sign "$SIGN_HASH" --identifier "com.brightkey.app" "$APP_BUNDLE"
else
  echo "Warning: '$CERT_NAME' not found in Keychain. Falling back to ad-hoc signing."
  codesign --force --deep --sign - --identifier "com.brightkey.app" "$APP_BUNDLE"
fi

echo "==> Verifying signature..."
codesign --verify --verbose=2 "$APP_BUNDLE"

echo "==> Built: $APP_BUNDLE"
