// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SudokuEngine",
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [
        .library(name: "SudokuEngine", targets: ["SudokuEngine"]),
        .library(name: "SudokuGame", targets: ["SudokuGame"]),
    ],
    targets: [
        .target(name: "SudokuEngine"),
        // The game rules (moves, scoring, hints, stats) on top of the engine. No UI imports.
        .target(name: "SudokuGame", dependencies: ["SudokuEngine"]),
        .testTarget(name: "SudokuGameTests", dependencies: ["SudokuGame"]),
        .testTarget(
            name: "SudokuEngineTests",
            dependencies: ["SudokuEngine"],
            resources: [.copy("Fixtures/vectors.json")]
        ),
    ]
)
