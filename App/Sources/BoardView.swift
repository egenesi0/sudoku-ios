import SwiftUI
import SudokuEngine

/// The 9×9 board: tap a cell to select it. Highlights its row, column and box, and the
/// cells with the same number; wrong numbers are red.
struct BoardView: View {
    var game: GameModel

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let cell = side / 9
            ZStack(alignment: .topLeading) {
                ForEach(0..<81, id: \.self) { i in
                    CellView(game: game, index: i, size: cell)
                        .frame(width: cell, height: cell)
                        .offset(x: CGFloat(colOf[i]) * cell, y: CGFloat(rowOf[i]) * cell)
                        .onTapGesture { game.selected = i }
                }
                GridLines()
                    .allowsHitTesting(false)
            }
            .frame(width: side, height: side)
            .clipShape(.rect(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(.primary.opacity(0.6), lineWidth: 2))
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

private struct CellView: View {
    var game: GameModel
    var index: Int
    var size: CGFloat

    var body: some View {
        let v = game.values[index]
        ZStack {
            Rectangle().fill(background)
            if v != 0 {
                Text("\(v)")
                    .font(.system(size: size * 0.56, weight: game.isGiven(index) ? .semibold : .regular, design: .rounded))
                    .foregroundStyle(foreground)
            }
        }
        .contentShape(.rect)
        .accessibilityElement()
        .accessibilityLabel("Row \(rowOf[index] + 1), column \(colOf[index] + 1)")
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(game.selected == index ? [.isButton, .isSelected] : .isButton)
    }

    private var accessibilityValue: String {
        let v = game.values[index]
        if v == 0 { return "empty" }
        if game.isGiven(index) { return "\(v), given" }
        return game.isWrong(index) ? "\(v), wrong" : "\(v)"
    }

    private var background: AnyShapeStyle {
        guard let s = game.selected else { return AnyShapeStyle(.clear) }
        if s == index { return AnyShapeStyle(.tint.opacity(0.4)) }
        let v = game.values[index]
        if v != 0 && v == game.values[s] { return AnyShapeStyle(.tint.opacity(0.2)) }
        if rowOf[s] == rowOf[index] || colOf[s] == colOf[index] || boxOf[s] == boxOf[index] {
            return AnyShapeStyle(.primary.opacity(0.07))
        }
        return AnyShapeStyle(.clear)
    }

    private var foreground: AnyShapeStyle {
        if game.isGiven(index) { return AnyShapeStyle(.primary) }
        if game.isWrong(index) { return AnyShapeStyle(.red) }
        return AnyShapeStyle(.tint)
    }
}

private struct GridLines: View {
    var body: some View {
        Canvas { ctx, size in
            let c = size.width / 9
            for k in 1..<9 {
                let thick = k % 3 == 0
                var p = Path()
                p.move(to: CGPoint(x: CGFloat(k) * c, y: 0))
                p.addLine(to: CGPoint(x: CGFloat(k) * c, y: size.height))
                p.move(to: CGPoint(x: 0, y: CGFloat(k) * c))
                p.addLine(to: CGPoint(x: size.width, y: CGFloat(k) * c))
                ctx.stroke(p, with: .color(.primary.opacity(thick ? 0.6 : 0.18)), lineWidth: thick ? 2 : 0.5)
            }
        }
    }
}
