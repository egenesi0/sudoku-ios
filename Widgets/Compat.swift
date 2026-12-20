import Foundation
import SudokuEngine

// What the app's own files (DateKey.swift, PlayScreen.swift) give the app. The widgets have
// their own copy; the app's screenshot page of the widgets (WidgetGallery.swift) uses the app's.

extension Calendar {
    /// Gregorian in the phone's time zone and language, as the app's day keys (DateKey.swift).
    static var gregorian: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = .current
        c.timeZone = .current
        return c
    }
}

extension Level {
    var title: String {
        switch self {
        case .easy: String(localized: "Easy")
        case .medium: String(localized: "Medium")
        case .hard: String(localized: "Hard")
        case .expert: String(localized: "Expert")
        case .master: String(localized: "Master")
        case .extreme: String(localized: "Extreme")
        }
    }
}
