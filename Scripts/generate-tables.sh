#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build ChessEndgameTrainer/Resources
swiftc -O -module-cache-path .build/SwiftCache ChessEndgameTrainer/Domain/Chess.swift ChessEndgameTrainer/Domain/Rules.swift ChessEndgameTrainer/Engine/TableIndex.swift Scripts/GenerateTables.swift -o .build/generate-tables
.build/generate-tables ChessEndgameTrainer/Resources
(cd ChessEndgameTrainer/Resources && shasum -a 256 dtm-v1-*.bin) > Scripts/tables.sha256
