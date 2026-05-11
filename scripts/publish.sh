#!/usr/bin/env bash
# Cut a new release of Frontboard end-to-end:
#   1. Read MARKETING_VERSION from project.yml
#   2. Refuse to run if the working tree is dirty or the tag already exists
#   3. Build + sign + notarize + DMG (release.sh)
#   4. Commit any in-tree changes (skipped if none)
#   5. Tag vX.Y.Z, push branch + tag
#   6. Create the GitHub release with the DMG attached
#   7. Update the Homebrew cask in ../homebrew-frontboard with new version + SHA256
#   8. Commit + push the tap
#
# Run from anywhere; uses script-relative paths.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TAP="${ROOT}/../homebrew-frontboard"
cd "${ROOT}"

if [[ ! -d "${TAP}" ]]; then
  echo "Tap clone not found at ${TAP}"
  echo "Clone it with: git clone git@github.com:ntedvs/homebrew-frontboard.git ${TAP}"
  exit 1
fi

VERSION="$(grep -E '^\s+MARKETING_VERSION:' project.yml | awk -F'"' '{print $2}')"
if [[ -z "${VERSION}" ]]; then
  echo "Could not read MARKETING_VERSION from project.yml"; exit 1
fi
TAG="v${VERSION}"
echo "==> Releasing ${TAG}"

if git rev-parse "${TAG}" >/dev/null 2>&1; then
  echo "Tag ${TAG} already exists. Bump MARKETING_VERSION in project.yml first."; exit 1
fi

if ! git diff --quiet || ! git diff --cached --quiet; then
  echo "==> Working tree has changes; committing them as 'Release ${TAG}'"
  git add -A
  git commit -m "Release ${TAG}"
fi

echo "==> Building + notarizing"
"${ROOT}/scripts/release.sh"

DMG="${ROOT}/dist/Frontboard-${VERSION}.dmg"
SHA256="$(shasum -a 256 "${DMG}" | awk '{print $1}')"
echo "    DMG:    ${DMG}"
echo "    SHA256: ${SHA256}"

echo "==> Pushing main + tag ${TAG}"
git push origin main
git tag "${TAG}"
git push origin "${TAG}"

echo "==> Creating GitHub release"
gh release create "${TAG}" "${DMG}" \
  --title "Frontboard ${TAG}" \
  --notes "Frontboard ${TAG}."

echo "==> Updating Homebrew cask"
cd "${TAP}"
git pull --rebase --quiet
CASK="Casks/frontboard.rb"

# Replace version and sha256 lines deterministically (matches `  version "..."` etc.)
sed -i.bak -E "s/^(  version )\"[^\"]+\"/\1\"${VERSION}\"/" "${CASK}"
sed -i.bak -E "s/^(  sha256 )\"[^\"]+\"/\1\"${SHA256}\"/" "${CASK}"
rm -f "${CASK}.bak"

if git diff --quiet "${CASK}"; then
  echo "    cask already up to date"
else
  git add "${CASK}"
  git commit -q -m "Bump frontboard to ${VERSION}"
  git push origin main
  echo "    cask updated"
fi

echo
echo "Released ${TAG}."
echo "  Install with:  brew upgrade --cask frontboard"
