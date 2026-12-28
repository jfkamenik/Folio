#!/bin/bash
# Offline package checks. On CI, exercise the payload without installing it as root.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export PYTHONDONTWRITEBYTECODE=1
/usr/bin/python3 -m unittest
/usr/bin/python3 linux/build.py
/usr/bin/python3 linux/build.py --release --output "$work/stable"
version=$(/usr/bin/python3 -c 'from linux.build import VERSION; print(VERSION)')
label="Folio-$version-linux"
stable="$work/stable/${label}_all.deb"
preview="dist/$label-preview_all.deb"
(cd dist && sha256sum -c "$label-preview.tar.gz.sha256" "$label-preview_all.deb.sha256")
(cd "$work/stable" && sha256sum -c ./*.sha256)
test "$(dpkg-deb --field "$stable" Version)" = "$version"
dpkg --compare-versions "$version" gt 1.2+linux1
dpkg --compare-versions "$version" gt "$(dpkg-deb --field "$preview" Version)"
cmp "dist/$label-preview.tar.gz" "$work/stable/$label.tar.gz"
dpkg-deb --extract "$preview" "$work/preview"
dpkg-deb --extract "$stable" "$work/deb"
diff -r "$work/preview" "$work/deb"
tar -xzf "$work/stable/$label.tar.gz" -C "$work"
app="$work/deb/usr/share/folio-arxiv"
grep -Fqx '[linux-preview]: Feed.png' "$app/linux/README.md"
cmp linux/Feed.png "$app/linux/Feed.png"
# Exercise the published install block without granting privileges or changing the host.
(
    umask 077
    mkdir "$work/Private Downloads"
    cp "$stable" "$stable.sha256" "$work/Private Downloads/"
    awk '/^### Ubuntu and Debian package$/ {section=1}
         section && /^```sh$/ {code=1; next}
         code && /^```$/ {exit}
         code' "$app/linux/README.md" > "$work/install-deb.sh"
    cd "$work/Private Downloads"
    sudo() {
        echo "$3" > ../apt-input
        test "$1 $2" = "apt install"
        test "$#" = 3
        [[ "$3" == /tmp/folio.*/Folio-*_all.deb ]]
        test "$(stat -c %a "${3%/*}")" = 711
        test "$(stat -c %a "$3")" = 644
        cmp "${3##*/}" "$3"
    }
    export -f sudo
    bash -u ../install-deb.sh
    test -s ../apt-input
    test ! -e "$(dirname "$(cat ../apt-input)")"
    test "$(stat -c %a .)" = 700
    test "$(stat -c %a "${stable##*/}")" = 600
    rm ../apt-input
    echo corrupt >> "${stable##*/}"
    if bash -u ../install-deb.sh > ../checksum.log 2>&1; then exit 1; fi
    test ! -e ../apt-input
)
desktop-file-validate "$work/deb/usr/share/applications/org.folio.ArxivReader.desktop"
test "$(dpkg-deb --field "$stable" Architecture)" = all
test -z "$(find "$work" \( -name API.txt -o -name '*.sqlite' -o -name '*.pyc' \) -print)"
test -z "$(find "$work/deb/usr" "$work/folio-arxiv" -type f -perm /022 -print)"
diff -r "$work/folio-arxiv/ui" "$app/ui"
# Keep the disposable bus and keyring separate from an existing desktop session.
# The launcher tests must also ignore any developer's library overrides.
unset DBUS_SESSION_BUS_ADDRESS GNOME_KEYRING_CONTROL FOLIO_HOME XDG_DATA_HOME XDG_CONFIG_HOME XDG_CACHE_HOME
export HOME="$work/test home" XDG_RUNTIME_DIR="$work/runtime"
mkdir -m 700 "$HOME" "$XDG_RUNTIME_DIR"
"$work/folio-arxiv/folio-arxiv" --morning
"$work/folio-arxiv/install.sh"
desktop-file-validate "$HOME/.local/share/applications/org.folio.ArxivReader.desktop"
"$HOME/.local/bin/folio-arxiv" --morning
"$work/deb/usr/bin/folio-arxiv" --morning
export NO_AT_BRIDGE=1 FOLIO_TEST_KEYRING=1
dbus-run-session -- xvfb-run -a -s '-screen 0 1280x960x24' /usr/bin/python3 -B qa/linux.py "$app"
