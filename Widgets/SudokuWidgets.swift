import SwiftUI
import WidgetKit

/// The app's widgets: New game and Daily on the Home Screen, Daily on the Lock Screen. They
/// read the WidgetSnapshot the app writes into the App Group (WidgetShare.swift) and open
/// the app with its sudoku:// links.
@main
struct SudokuWidgets: WidgetBundle {
    var body: some Widget {
        NewGameWidget()
        DailyWidget()
        DailyLockWidget()
    }
}
