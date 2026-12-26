#!/bin/bash
# Offline package checks. On CI, exercise the payload without installing it as root.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export PYTHONDONTWRITEBYTECODE=1
/usr/bin/python3 -m unittest
/usr/bin/python3 linux/build.py
version=$(/usr/bin/python3 -c 'from linux.build import LABEL; print(LABEL)')
(cd dist && sha256sum -c "$version.tar.gz.sha256" "${version}_all.deb.sha256")
dpkg-deb --extract "dist/${version}_all.deb" "$work/deb"
tar -xzf "dist/$version.tar.gz" -C "$work"
app="$work/deb/usr/share/folio-arxiv"
desktop-file-validate "$work/deb/usr/share/applications/org.folio.ArxivReader.desktop"
test "$(dpkg-deb --field "dist/${version}_all.deb" Architecture)" = all
test -z "$(find "$work" \( -name API.txt -o -name '*.sqlite' -o -name '*.pyc' \) -print)"
test -z "$(find "$work/deb/usr" "$work/folio-arxiv" -type f -perm /022 -print)"
diff -r "$work/folio-arxiv/ui" "$app/ui"
export HOME="$work/test home"
mkdir -p "$HOME"
"$work/folio-arxiv/folio-arxiv" --morning
"$work/folio-arxiv/install.sh"
desktop-file-validate "$HOME/.local/share/applications/org.folio.ArxivReader.desktop"
"$HOME/.local/bin/folio-arxiv" --morning
"$work/deb/usr/bin/folio-arxiv" --morning
export NO_AT_BRIDGE=1 FOLIO_TEST_KEYRING=1
dbus-run-session -- xvfb-run -a -s '-screen 0 1280x960x24' /usr/bin/python3 -B qa/linux.py "$app"
