#!/bin/sh
# Install the unpacked portable build for this account.
set -eu
cd "$(dirname "$0")"
base="$HOME/.local"
app="$base/share/folio-arxiv"
unit="$base/share/systemd/user"
desktop="$base/share/applications"
icon="$base/share/icons/hicolor/scalable/apps"
id=org.folio.ArxivReader
if [ -e "$base/bin/folio-arxiv" ] && [ "$(readlink "$base/bin/folio-arxiv" || true)" != "../share/folio-arxiv/folio-arxiv" ]; then
    echo "Another launcher already exists at $base/bin/folio-arxiv." >&2
    exit 1
fi
mkdir -p "$app" "$base/bin" "$unit" "$desktop" "$icon"
cp -R engine.py feeds.py profiles.py ranking.py LICENSE ui linux folio-arxiv "$app/"
ln -sfn ../share/folio-arxiv/folio-arxiv "$base/bin/folio-arxiv"
cp "linux/$id.svg" "$icon/"
# Quote and escape the absolute path according to the desktop entry specification.
python3 - "$base/bin/folio-arxiv" "linux/$id.desktop" "$desktop/$id.desktop" <<'PY'
from pathlib import Path
import sys
exe, source, target = sys.argv[1:]
for c in ('\\', '"', '$', chr(96)):
    exe = exe.replace(c, '\\' + c)
exe = exe.replace('\\', '\\\\').replace('%', '%%')
Path(target).write_text(Path(source).read_text().replace('Exec=folio-arxiv', 'Exec="' + exe + '"'))
PY
sed 's|^ExecStart=/usr/bin/|ExecStart=%h/.local/bin/|' linux/folio-arxiv.service > "$unit/folio-arxiv.service"
cp linux/folio-arxiv.timer "$unit/"
systemctl --user daemon-reload 2>/dev/null || true
echo "Folio installed. Open it from your application menu or run $base/bin/folio-arxiv."
