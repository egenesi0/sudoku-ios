import Foundation
import SudokuEngine

/// Launch arguments used by CI to open the app on a given screen for screenshots:
///   -tab play|daily|me   -level easy…extreme   -seed 42   -demoMoves 12
enum Launch {
    static let arguments = ProcessInfo.processInfo.arguments

    static func value(_ name: String) -> String? {
        guard let i = arguments.firstIndex(of: "-" + name), i + 1 < arguments.count else { return nil }
        return arguments[i + 1]
    }

    static var tab: AppTab { value("tab").flatMap(AppTab.init(rawValue:)) ?? .play }
    static var level: Level { value("level").flatMap(Level.init(rawValue:)) ?? .easy }
    static var seed: UInt32? { value("seed").flatMap { UInt32($0) } }
    static var demoMoves: Int { value("demoMoves").flatMap { Int($0) } ?? 0 }
}
