#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <version-tag>  (e.g. $0 v1.0.0)"
  exit 1
fi

TAG="$1"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "==> Running unit tests..."
swift test

echo "==> Building signed BrightKey.dmg..."
./scripts/build_dmg.sh
shasum -a 256 dist/BrightKey.dmg > dist/BrightKey.dmg.sha256

echo "==> Tagging $TAG..."
if ! git rev-parse "$TAG" >/dev/null 2>&1; then
  git tag -a "$TAG" -m "BrightKey $TAG"
fi
git push origin "$TAG"

echo "==> Publishing GitHub Release $TAG..."
if gh release view "$TAG" >/dev/null 2>&1; then
  gh release upload "$TAG" dist/BrightKey.dmg dist/BrightKey.dmg.sha256 --clobber
else
  gh release create "$TAG" \
    dist/BrightKey.dmg \
    dist/BrightKey.dmg.sha256 \
    --title "BrightKey $TAG" \
    --notes "Native macOS 13+ Apple Silicon external display brightness controller via DDC/CI with gamma fallback.

### Install
1. Download **BrightKey.dmg** and drag **BrightKey.app** to **Applications**.
2. First launch: right-click **BrightKey.app** → **Open** → **Open** (or run \`xattr -dr com.apple.quarantine /Applications/BrightKey.app\`).
3. Enable **BrightKey** in **System Settings → Privacy & Security → Accessibility**."
fi

echo "==> Release published!"
gh release view "$TAG" --json url -q .url
