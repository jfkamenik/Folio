#!/bin/sh
# Exercise the reader and shared summary client without an iPhone, network or API key.
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d -t folio-swift)
trap 'rm -rf "$work"' EXIT
xcrun swiftc -swift-version 6 -warnings-as-errors -module-cache-path "$work/modules" \
  Folio/Library.swift Folio/Metadata.swift Folio/Arxiv.swift Folio/Ranking.swift \
  Folio/Browsing.swift Folio/Reader.swift Folio/Storage.swift Folio/Summaries/*.swift \
  Tests/CoreTests.swift Tests/SummaryTests.swift -o "$work/CoreTests"
"$work/CoreTests" "$work/database"
