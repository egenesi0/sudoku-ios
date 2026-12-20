import SwiftUI
import UIKit

/// Colours and fonts from the mockups (docs/mockups/redesign). Each colour has a light and a dark value.
extension Color {
    private static func dynamic(_ light: UInt32, _ dark: UInt32, alpha: CGFloat = 1) -> Color {
        Color(uiColor: UIColor { traits in
            let v = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((v >> 16) & 0xff) / 255, green: CGFloat((v >> 8) & 0xff) / 255,
                           blue: CGFloat(v & 0xff) / 255, alpha: alpha)
        })
    }

    /// Screen background in light mode and in the standard dark mode. Views use the
    /// `.appBackground` style, which turns pure black in dark mode when "Pure black" is on.
    static let appBackgroundStandard = dynamic(0xf6f9fc, 0x1b1b1b)
    /// Cards, list rows, the board.
    static let card = dynamic(0xffffff, 0x262626)
    /// Buttons and chips on a card.
    static let card2 = dynamic(0xf7f9fb, 0x303030)
    /// Thin separators and grid lines.
    static let line = dynamic(0xe3e8ee, 0x3a3a3a)
    static let textSecondary = dynamic(0x77756f, 0x9a9a9f)
    static let accentSoft = dynamic(0xdfe3f7, 0x3b4160)
    /// Text on an accent-filled button.
    static let onAccent = dynamic(0xffffff, 0x0f1a4a)
    static let danger = dynamic(0xc8324f, 0xff8fa8)
    static let dangerSoft = dynamic(0xf8dde3, 0x4a1d2a)
    /// Hint explanations.
    static let gold = dynamic(0x9a6a00, 0xf5b942)
    static let goldSoft = dynamic(0xf6ead0, 0x3d3220)
}

extension EnvironmentValues {
    /// Settings > Appearance > Pure black: a black (OLED) screen background in dark mode.
    @Entry var pureBlack = false
}

/// The screen background: the app's light or dark background, or black in dark mode when
/// Pure black is on.
struct AppBackgroundStyle: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> Color {
        environment.colorScheme == .dark && environment.pureBlack ? .black : .appBackgroundStandard
    }
}

extension ShapeStyle where Self == AppBackgroundStyle {
    static var appBackground: AppBackgroundStyle { AppBackgroundStyle() }
}

/// Syne (OFL) for titles and digits; the rest of the text is the system font.
enum Syne: String {
    case semiBold = "Syne-SemiBold"
    case bold = "Syne-Bold"
    case extraBold = "Syne-ExtraBold"
}

extension Font {
    static func syne(_ weight: Syne, size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(weight.rawValue, size: size, relativeTo: style)
    }

    /// A fixed size that doesn't follow Dynamic Type, for digits that must fit a cell.
    static func syneFixed(_ weight: Syne, size: CGFloat) -> Font {
        .custom(weight.rawValue, fixedSize: size)
    }

    static let screenTitle = Font.syne(.extraBold, size: 34, relativeTo: .largeTitle)
}

/// Small spaced capitals above a title ("CONTINUE", "SOLVED · HARD").
struct Eyebrow: View {
    var text: Text
    var color: Color = .accentColor

    init(_ key: LocalizedStringKey, color: Color = .accentColor) {
        self.text = Text(key)
        self.color = color
    }

    @_disfavoredOverload
    init<S: StringProtocol>(_ text: S, color: Color = .accentColor) {
        self.text = Text(text)
        self.color = color
    }

    var body: some View {
        text.textCase(.uppercase)
            .font(.caption.weight(.semibold))
            .tracking(2)
            .foregroundStyle(color)
    }
}

/// "4:21" or "1:04:21".
func formatTime(_ seconds: Int) -> String {
    let h = seconds / 3600, m = (seconds % 3600) / 60, s = seconds % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
}

func formatNumber(_ n: Int) -> String { n.formatted(.number) }
