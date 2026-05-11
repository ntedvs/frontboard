#!/usr/bin/env bash
# Build a release Frontboard.app, sign with Developer ID, notarize, staple,
# and package into Frontboard-<version>.dmg under dist/.
#
# Requires:
#   - xcodegen (brew install xcodegen)
#   - create-dmg (brew install create-dmg)
#   - Developer ID Application cert in keychain
#   - notarytool credentials stored as "frontboard-notary"
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT}"

IDENTITY="Developer ID Application: Nathaniel Davis (N4J9845648)"
KEYCHAIN_PROFILE="frontboard-notary"
SCHEME="Frontboard"
PROJECT="Frontboard.xcodeproj"
BUILD_DIR="${ROOT}/build-release"
EXPORT_DIR="${BUILD_DIR}/export"
DIST_DIR="${ROOT}/dist"

echo "==> Regenerating Xcode project"
xcodegen --quiet

echo "==> Reading version"
VERSION="$(grep -E '^\s+MARKETING_VERSION:' project.yml | awk -F'"' '{print $2}')"
if [[ -z "${VERSION}" ]]; then
  echo "Could not read MARKETING_VERSION from project.yml"; exit 1
fi
echo "    version = ${VERSION}"

echo "==> Cleaning previous build"
rm -rf "${BUILD_DIR}" "${DIST_DIR}"
mkdir -p "${BUILD_DIR}" "${DIST_DIR}"

echo "==> Archiving"
xcodebuild \
  -project "${PROJECT}" \
  -scheme "${SCHEME}" \
  -configuration Release \
  -archivePath "${BUILD_DIR}/Frontboard.xcarchive" \
  -destination "generic/platform=macOS" \
  CODE_SIGN_IDENTITY="${IDENTITY}" \
  CODE_SIGN_STYLE=Manual \
  DEVELOPMENT_TEAM=N4J9845648 \
  archive >/dev/null

echo "==> Exporting signed .app"
cat > "${BUILD_DIR}/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>developer-id</string>
    <key>teamID</key>
    <string>N4J9845648</string>
    <key>signingStyle</key>
    <string>manual</string>
    <key>signingCertificate</key>
    <string>Developer ID Application</string>
</dict>
</plist>
EOF

xcodebuild -exportArchive \
  -archivePath "${BUILD_DIR}/Frontboard.xcarchive" \
  -exportPath "${EXPORT_DIR}" \
  -exportOptionsPlist "${BUILD_DIR}/ExportOptions.plist" >/dev/null

APP="${EXPORT_DIR}/Frontboard.app"

echo "==> Verifying signature"
codesign --verify --deep --strict --verbose=2 "${APP}"

echo "==> Creating DMG"
DMG="${DIST_DIR}/Frontboard-${VERSION}.dmg"
create-dmg \
  --volname "Frontboard ${VERSION}" \
  --window-pos 200 120 \
  --window-size 540 360 \
  --icon-size 96 \
  --icon "Frontboard.app" 140 170 \
  --app-drop-link 400 170 \
  --no-internet-enable \
  "${DMG}" \
  "${APP}" >/dev/null

echo "==> Submitting for notarization (this can take a few minutes)"
xcrun notarytool submit "${DMG}" \
  --keychain-profile "${KEYCHAIN_PROFILE}" \
  --wait

echo "==> Stapling notarization ticket to DMG"
xcrun stapler staple "${DMG}"

echo "==> Stapling notarization ticket to .app inside DMG (best practice)"
xcrun stapler staple "${APP}"

echo "==> Verifying Gatekeeper acceptance"
spctl --assess --type execute --verbose=4 "${APP}" || true

echo
echo "Done. DMG ready at: ${DMG}"
echo "SHA256:"
shasum -a 256 "${DMG}"
