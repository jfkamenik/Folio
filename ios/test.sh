#!/bin/sh
# Exercise the exact Foundation code used by the app without an iPhone or network.
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d -t folio-swift)
trap 'rm -rf "$work"' EXIT
xcrun swiftc -swift-version 6 -warnings-as-errors -module-cache-path "$work/modules" \
  Folio/Library.swift Folio/Metadata.swift Folio/Arxiv.swift Folio/Ranking.swift \
  Folio/Storage.swift Tests/CoreTests.swift -o "$work/CoreTests"
"$work/CoreTests" "$work/database"
