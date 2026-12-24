#!/bin/bash
# New install. No overwriting of other apps or existing library state.
set -euo pipefail
cd "$(dirname "$0")"
target="$HOME/Applications/Folio.app"
if [[ -e "$target" || -L "$target" ]]; then
    echo "$target exists. Move the old version elsewhere before installing." >&2
    exit 1
fi
stage=$(bash build.sh)
mkdir -p "$HOME/Applications"
ditto "$stage" "$target"
codesign --verify --strict "$target"
if [[ $# == 1 ]]; then
    python3 -B -I "$target/Contents/Resources/engine.py" bootstrap "$1"
fi
python3 -B -I schedule.py install
