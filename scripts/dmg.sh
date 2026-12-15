#!/usr/bin/env bash
# Packages build/NekoBar.app into a compressed drag-and-drop build/NekoBar.dmg.
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/NekoBar.app"
DMG="build/NekoBar.dmg"
STAGE="build/dmg-stage"

if [[ ! -d "$APP" ]]; then
  echo "error: $APP not found; run scripts/bundle.sh first" >&2
  exit 1
fi

rm -rf "$STAGE" "$DMG"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

hdiutil create \
  -volname "NekoBar" \
  -srcfolder "$STAGE" \
  -ov \
  -format UDZO \
  "$DMG"

rm -rf "$STAGE"
if [[ "${SIGN_IDENTITY:--}" != "-" ]]; then
  codesign --force --timestamp --sign "$SIGN_IDENTITY" "$DMG"
fi
echo "Built $DMG ($(du -sh "$DMG" | cut -f1))"
