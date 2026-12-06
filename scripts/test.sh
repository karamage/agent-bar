#!/usr/bin/env bash
# `swift test` that also works with only the Command Line Tools installed
# (they ship Swift Testing outside the default framework search path).
set -euo pipefail
cd "$(dirname "$0")/.."
F=/Library/Developer/CommandLineTools/Library/Developer/Frameworks
if [[ -d "$F/Testing.framework" ]] && ! xcode-select -p | grep -q Xcode.app; then
  L=/Library/Developer/CommandLineTools/Library/Developer/usr/lib
  exec swift test -Xswiftc -F"$F" -Xlinker -F"$F" -Xlinker -rpath -Xlinker "$F" -Xlinker -rpath -Xlinker "$L" "$@"
fi
exec swift test "$@"
