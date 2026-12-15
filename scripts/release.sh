#!/usr/bin/env bash
# Builds a universal Developer ID-signed, Apple-notarized, stapled NekoBar.dmg and NekoBar.zip.
# Usage:
#   VERSION=0.2.0 NOTARY_PROFILE=nekobar-notary scripts/release.sh
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${VERSION:-$(git describe --tags --abbrev=0 2>/dev/null | sed 's/^v//' || echo 0.2.0)}"
NOTARY_PROFILE="${NOTARY_PROFILE:-nekobar-notary}"
SIGN_IDENTITY="${SIGN_IDENTITY:-$(security find-identity -v -p codesigning | sed -n 's/.*"\(Developer ID Application:[^"]*\)".*/\1/p' | head -n 1)}"

if [[ -z "$SIGN_IDENTITY" ]]; then
  echo "error: no 'Developer ID Application' certificate found in Keychain." >&2
  exit 1
fi

echo "==> Building & signing NekoBar v$VERSION with: $SIGN_IDENTITY"
VERSION="$VERSION" UNIVERSAL=1 SIGN_IDENTITY="$SIGN_IDENTITY" scripts/bundle.sh
codesign --verify --deep --strict --verbose=2 build/NekoBar.app

echo "==> Packaging & signing build/NekoBar.dmg"
SIGN_IDENTITY="$SIGN_IDENTITY" scripts/dmg.sh
codesign --verify --verbose=2 build/NekoBar.dmg

echo "==> Submitting build/NekoBar.dmg for Apple notarization (profile: $NOTARY_PROFILE)"
xcrun notarytool submit build/NekoBar.dmg --keychain-profile "$NOTARY_PROFILE" --wait

echo "==> Stapling notarization ticket to NekoBar.dmg and NekoBar.app"
xcrun stapler staple build/NekoBar.dmg
xcrun stapler validate build/NekoBar.dmg
xcrun stapler staple build/NekoBar.app
xcrun stapler validate build/NekoBar.app

echo "==> Packaging notarized build/NekoBar.zip"
rm -f build/NekoBar.zip
(cd build && ditto -c -k --keepParent NekoBar.app NekoBar.zip)

echo "==> Gatekeeper assessment"
spctl -a -vvv -t exec build/NekoBar.app
echo "Done: build/NekoBar.dmg & build/NekoBar.zip (v$VERSION, signed & notarized)"
