#!/usr/bin/env bash
# Regenerates Tests/SudokuEngineTests/Fixtures/vectors.json from the web game's engine.
#
#   scripts/update-vectors.sh [ref]          # ref of egenesi0/sudoku-game, default main
#   GAME_DIR=../sudoku-game scripts/update-vectors.sh   # use a local checkout as it is
#
# Needs git and Node.js. Run it after any change to sudoku-game's js/engine.js or to the
# daily rules, then make `swift test` pass again.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
out="$here/Tests/SudokuEngineTests/Fixtures"
ref="${1:-main}"

if [[ -n "${GAME_DIR:-}" ]]; then
    game="$(cd "$GAME_DIR" && pwd)"
else
    game="$(mktemp -d)"
    trap 'rm -rf "$game"' EXIT
    git clone --quiet https://github.com/egenesi0/sudoku-game.git "$game"
    git -C "$game" checkout --quiet "$ref"
fi

node "$game/scripts/vectors.mjs" > "$out/vectors.json"
commit="$(git -C "$game" rev-parse HEAD)"
echo "egenesi0/sudoku-game $commit" > "$out/SOURCE"
echo "vectors.json written from sudoku-game $commit"
