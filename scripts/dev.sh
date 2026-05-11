#!/usr/bin/env bash
# Build and run Frontboard.app for local development.
# Running from /Applications is required for SMAppService (Launch at Login) to work.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

echo "==> Killing any running Frontboard"
pkill -x Frontboard || true

echo "==> Regenerating Xcode project"
xcodegen --quiet

echo "==> Building"
xcodebuild -project Frontboard.xcodeproj -scheme Frontboard -configuration Debug \
  -derivedDataPath build build >/dev/null

APP="build/Build/Products/Debug/Frontboard.app"
DEST="/Applications/Frontboard.app"

echo "==> Installing to ${DEST}"
trash "${DEST}" 2>/dev/null || rm -rf "${DEST}" 2>/dev/null || true
cp -R "${APP}" "${DEST}"

echo "==> Launching"
open "${DEST}"
echo "Done."
