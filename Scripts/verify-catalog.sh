#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc -O -module-cache-path .build/SwiftCache ChessEndgameTrainer/Domain/*.swift \
  ChessEndgameTrainer/Data/FEN.swift ChessEndgameTrainer/Data/Lessons.swift \
  ChessEndgameTrainer/Engine/TableIndex.swift Scripts/ReplayCatalog.swift -o .build/verify-catalog
.build/verify-catalog
