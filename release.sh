#!/bin/bash
# Produce a universal app and a checksum without copying local library state.
set -euo pipefail
cd "$(dirname "$0")"
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Info.plist)
name="Folio-$version-macOS-universal.zip"
python3 -B -m unittest
app=$(bash build.sh)
xcrun lipo "$app/Contents/MacOS/Folio" -verify_arch arm64 x86_64
mkdir -p dist
ditto -c -k --noextattr --norsrc --keepParent "$app" "dist/$name"
check=$(mktemp -d "${TMPDIR:-/private/tmp}/folio-check.XXXXXXXX")
ditto -x -k "dist/$name" "$check"
codesign --verify --strict --all-architectures "$check/Folio.app"
FOLIO_HOME="$check/library" python3 -I -B "$check/Folio.app/Contents/Resources/engine.py" <<< '{"op":"view"}' |
  python3 -c 'import json,sys; v=json.load(sys.stdin)["result"]; assert v["profile"] is None and not v["researchers"]'
cd dist
shasum -a 256 "$name" | tee "$name.sha256"
