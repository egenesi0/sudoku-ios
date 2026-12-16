# Sudoku for iOS

The native iOS app of [Sudoku](https://sudoku.egenesio.com), written in SwiftUI so it looks and feels like an iPhone app (Liquid Glass, native sheets, menus and haptics).

The web game lives in [egenesi0/sudoku-game](https://github.com/egenesi0/sudoku-game); the Android app wraps it with Capacitor in [egenesi0/sudoku-android](https://github.com/egenesi0/sudoku-android). This repo replaces the old Capacitor iOS build and ships under the same bundle ID, `com.egenesio.sudoku`.

## Status

| Milestone | What | State |
| --- | --- | --- |
| M0 | `SudokuEngine`: Swift port of the web game's engine, checked against test vectors | done |
| M1 | App skeleton, CI screenshots, TestFlight | in progress |
| M2 | Play screen | |
| M3 | Home, Daily, Stats, Me, settings, languages, reminders | |
| M4 | Migration of 1.x data, parity checks | |
| M5 | Polish and App Store release (2.0) | |

## SudokuEngine

A Swift package with no UIKit or SwiftUI, so it builds and tests on Linux too.

| File | Port of `js/engine.js` |
| --- | --- |
| `Random.swift` | `hashSeed`, `mulberry32`, `shuffle` |
| `Solver.swift` | `countSolutions`, `solve` (backtracking with bitmasks) |
| `LogicSolver.swift` | human-style solver and `grade` (techniques 1 to 5) |
| `Hints.swift` | `nextStep`, `explainStep` |
| `Generator.swift` | `LEVELS`, `generate` |
| `Daily.swift` | the daily puzzle rules from `js/game.js` (`DAILY_LEVELS`, seed `daily:YYYY-MM-DD`) |

```swift
import SudokuEngine

let today = Daily.puzzle(for: "2026-12-16")    // same puzzle as the website and Android
let game = generate(.expert, seed: 42)
let hint = nextStep(game.puzzle, prefer: 10)
```

### Same puzzles on every platform

The daily puzzle has to be identical everywhere, so the port must match the JavaScript bit for bit. `Tests/SudokuEngineTests/Fixtures/vectors.json` is written by [`scripts/vectors.mjs`](https://github.com/egenesi0/sudoku-game/blob/main/scripts/vectors.mjs) in sudoku-game: hashes, random numbers, puzzles for every level, 400 daily puzzles from 2026-12-01, grades, pencil marks and hints. `swift test` must reproduce all of them. `Fixtures/SOURCE` names the sudoku-game commit they came from.

When `js/engine.js` or the daily rules change in sudoku-game:

```bash
scripts/update-vectors.sh            # needs git and Node.js
swift test                           # fix the Swift port until it passes
```

## Design

The target design is in [`docs/mockups/redesign`](docs/mockups/redesign) (moved from [sudoku-android](https://github.com/egenesi0/sudoku-android), formerly sudoku-mobile): Syne titles and digits, a mistakes chip, accent switches and a floating glass tab bar.

## Development

No Mac needed for the engine: install the [Swift toolchain](https://www.swift.org/install/linux/) (6.2 or later) and run

```bash
swift test
```

GitHub Actions runs the tests on Linux and macOS for every push and pull request.

### The app

The Xcode project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen) from `App/project.yml`, so only the spec is committed. On a Mac with Xcode 26:

```bash
brew install xcodegen
cd App && xcodegen && open Sudoku.xcodeproj
```

Without a Mac, CI does the work:

- `.github/workflows/app.yml` builds the app for the Simulator on every push and pull request, then runs `scripts/screenshots.sh`, which takes light and dark screenshots of each screen. They are in the run's `screenshots` artifact.
- `.github/workflows/testflight.yml` (Run workflow on the Actions tab) archives the app and uploads it to TestFlight. It needs the secrets `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_P8`. The build number is `CURRENT_PROJECT_VERSION` in `App/project.yml` plus the run number (20.1, 20.2, ...), above every 1.x build.

Launch arguments set the starting state for screenshots (they use a throwaway store): `-screen home|play|hint|win|over|daily|me`, `-level easy…extreme`, `-seed N`, `-demoMoves N` (fills N correct cells).

## License

MIT, see [LICENSE](LICENSE).

## Development

[Claude](https://claude.ai), Anthropic's AI assistant, is used to assist in the development of this project.
