#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
stage=$(mktemp -d "${TMPDIR:-/private/tmp}/folio-build.XXXXXXXX")
app="$stage/Folio.app"
resources="$app/Contents/Resources"
mkdir -p "$resources" "$app/Contents/MacOS"
cp Info.plist "$app/Contents/"
mkdir -p "$resources/ui/katex/fonts"
cp ui/folio.css ui/folio.js ui/index.html "$resources/ui/"
cp ui/katex/{LICENSE,katex.min.js,katex.min.css} "$resources/ui/katex/"
cp ui/katex/fonts/KaTeX_*.woff2 "$resources/ui/katex/fonts/"
cp engine.py feeds.py profiles.py ranking.py schedule.py Folio.icns LICENSE "$resources/"
opts=(-module-cache-path "${TMPDIR:-/private/tmp}/folio-module-cache")
sources=(Folio.swift SummaryBridge.swift ios/Folio/Summaries/*.swift)
if [[ ${1:-} == --qa ]]; then
    /usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier org.folio.arxiv-reader.qa' "$app/Contents/Info.plist"
    xcrun swiftc -parse-as-library "${opts[@]}" -DQA "${sources[@]}" -o "$app/Contents/MacOS/Folio"
else
    for arch in arm64 x86_64; do
        xcrun swiftc -parse-as-library "${opts[@]}" -O -target "$arch-apple-macosx14.0" "${sources[@]}" -o "$stage/$arch"
    done
    xcrun lipo -create "$stage/arm64" "$stage/x86_64" -output "$app/Contents/MacOS/Folio"
fi
codesign --force --sign - "$app"
codesign --verify --strict "$app"
printf '%s\n' "$app"
