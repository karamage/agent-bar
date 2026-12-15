#!/usr/bin/env bash
# Builds build/NekoBar.app. Works with just the Command Line Tools (no Xcode).
#   scripts/bundle.sh               # native arch
#   UNIVERSAL=1 scripts/bundle.sh   # arm64 + x86_64
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${VERSION:-$(git describe --tags --abbrev=0 2>/dev/null | sed 's/^v//' || true)}"
VERSION="${VERSION:-0.1.0}"
BUILD="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
APP="build/NekoBar.app"
FLAGS=(-c release -Xswiftc -Osize -Xswiftc -enforce-exclusivity=unchecked -Xlinker -dead_strip)

build_arch() {
  swift build "${FLAGS[@]}" --triple "$1-apple-macosx14.0" >&2
  swift build "${FLAGS[@]}" --triple "$1-apple-macosx14.0" --show-bin-path
}

if [[ "${UNIVERSAL:-0}" == "1" ]]; then
  ARM="$(build_arch arm64)"; X86="$(build_arch x86_64)"
  BIN="build/universal"; mkdir -p "$BIN"
  for exe in AgentBar agentbar-hook; do lipo -create "$ARM/$exe" "$X86/$exe" -output "$BIN/$exe"; done
else
  swift build "${FLAGS[@]}" >&2
  BIN="$(swift build "${FLAGS[@]}" --show-bin-path)"
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/AgentBar" "$BIN/agentbar-hook" "$APP/Contents/MacOS/"
strip -x "$APP/Contents/MacOS/AgentBar" "$APP/Contents/MacOS/agentbar-hook"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
sed -e "s/__VERSION__/$VERSION/" -e "s/__BUILD__/$BUILD/" Resources/Info.plist > "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"

# Sign with Developer ID (with secure timestamp for notarization) or ad-hoc "-" locally.
SIGN_FLAGS=(--force --options runtime --sign "${SIGN_IDENTITY:--}")
if [[ "${SIGN_IDENTITY:--}" != "-" ]]; then
  SIGN_FLAGS+=(--timestamp)
fi
codesign "${SIGN_FLAGS[@]}" "$APP/Contents/MacOS/agentbar-hook"
codesign "${SIGN_FLAGS[@]}" "$APP"

echo "Built $APP ($(du -sh "$APP" | cut -f1)) v$VERSION"
