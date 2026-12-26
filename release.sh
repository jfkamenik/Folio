#!/bin/bash
# Build and verify a local installer without installing or publishing it.
set -euo pipefail
cd "$(dirname "$0")"
if [[ $# -gt 1 || ( $# -eq 1 && $1 != --preview ) ]]; then
    echo "Usage: bash release.sh [--preview]" >&2
    exit 2
fi
python3 -B -m unittest
app=$(bash build.sh)
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")
label=$version
if [[ ${1:-} == --preview ]]; then
    build=$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$app/Contents/Info.plist")
    label="$version-preview-$build"
fi
name="Folio-$label-macOS-universal.pkg"
stage=$(mktemp -d "${TMPDIR:-/private/tmp}/folio-installer.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT

# The home-only distribution makes /Applications relative to the user's home.
# Never follow a relocated copy. The morning job needs this exact path.
mkdir "$stage/root" "$stage/resources"
ditto --noextattr --norsrc "$app" "$stage/root/Folio.app"
cp packaging/Welcome.html "$stage/resources/"
pkgbuild --analyze --root "$stage/root" "$stage/bundles.plist"
/usr/libexec/PlistBuddy -c 'Set :0:BundleIsRelocatable false' "$stage/bundles.plist"
pkgbuild --root "$stage/root" --component-plist "$stage/bundles.plist" \
  --identifier org.folio.arxiv-reader.pkg --version "$version" \
  --install-location /Applications "$stage/Folio.pkg"
productbuild --distribution packaging/Distribution.xml --resources "$stage/resources" \
  --package-path "$stage" "$stage/$name"

python3 -I -B packaging/verify.py "$stage/$name"
mkdir -p dist
mv "$stage/$name" "dist/$name"
cd dist
LC_ALL=C shasum -a 256 "$name" | tee "$name.sha256"
