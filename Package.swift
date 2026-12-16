// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SudokuEngine",
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [
        .library(name: "SudokuEngine", targets: ["SudokuEngine"]),
    ],
    targets: [
        .target(name: "SudokuEngine"),
        .testTarget(
            name: "SudokuEngineTests",
            dependencies: ["SudokuEngine"],
            resources: [.copy("Fixtures/vectors.json")]
        ),
    ]
)
