import StoreKit
import SwiftUI

/// The tip jar (mockup ios-12, without the icon at Eli's request): three consumable in-app
/// purchases that unlock nothing. Prices come from the App Store. The products must exist in
/// App Store Connect with these ids.
@MainActor
@Observable
final class TipJar {
    static let ids = ["com.egenesio.sudoku.tip.coffee", "com.egenesio.sudoku.tip.cake", "com.egenesio.sudoku.tip.big"]
    static let countKey = "tips.count"

    private(set) var products: [Product] = []
    private(set) var loading = true
    private(set) var buying: String?
    private(set) var thanked = false
    var count: Int = UserDefaults.standard.integer(forKey: countKey)
    private var updates: Task<Void, Never>?

    init() {
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result {
                    await t.finish()
                    self?.addTip()
                }
            }
        }
    }

    func load() async {
        loading = true
        let found = (try? await Product.products(for: Self.ids)) ?? []
        products = found.sorted { (Self.ids.firstIndex(of: $0.id) ?? 0) < (Self.ids.firstIndex(of: $1.id) ?? 0) }
        loading = false
    }

    func buy(_ product: Product) async {
        buying = product.id
        defer { buying = nil }
        guard let result = try? await product.purchase() else { return }
        if case .success(let verification) = result, case .verified(let t) = verification {
            await t.finish()
            addTip()
        }
    }

    private func addTip() {
        count += 1
        UserDefaults.standard.set(count, forKey: Self.countKey)
        thanked = true
        Feedback.shared.play(.win)
    }
}

/// The sheet fits its content (no blank space under it) and closes with a swipe down, so it has
/// no close button.
struct TipJarSheet: View {
    @State private var jar = TipJar()
    /// The content's height, for the sheet's detent.
    @State private var height: CGFloat = 520

    private let rows: [(id: String, icon: String, title: LocalizedStringKey, note: LocalizedStringKey)] = [
        (TipJar.ids[0], "cup.and.saucer", "Coffee", "A small thank you"),
        (TipJar.ids[1], "birthday.cake", "Cake", "For a good streak"),
        (TipJar.ids[2], "gift", "Big tip", "You're the best"),
    ]

    var body: some View {
        ScrollView {
            content
                .padding(.horizontal, 20)
                .padding(.top, 28)
                .padding(.bottom, 20)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .task { await jar.load() }
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
        .sheetBackground()
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Support the\ndevelopment")
                .font(.syne(.extraBold, size: 30, relativeTo: .title))
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)
            Text("Sudoku has no ads and no subscriptions, and everything is free. If you enjoy it, a tip helps keep it that way.")
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 10) {
                ForEach(rows, id: \.id) { row in
                    let product = jar.products.first { $0.id == row.id }
                    HStack(spacing: 14) {
                        IconTile(systemName: row.icon)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.title).font(.body.weight(.medium))
                            Text(row.note).font(.footnote).foregroundStyle(Color.textSecondary)
                        }
                        Spacer()
                        Button {
                            if let product { Task { await jar.buy(product) } }
                        } label: {
                            Group {
                                if jar.buying == row.id { ProgressView() }
                                else { Text(product?.displayPrice ?? demoPrice(row.id)) }
                            }
                            .font(.headline.monospacedDigit())
                            .frame(minWidth: 64, minHeight: 30)
                        }
                        .buttonStyle(.glassProminent)
                        .disabled((product == nil && !Self.demo) || jar.buying != nil)
                    }
                    .padding(14)
                    .cardBackground(.card2, cornerRadius: 20)
                }
            }
            if !jar.loading && jar.products.isEmpty && !Self.demo {
                Text("Tips aren't available right now. Try again later.")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
            } else {
                Text("Tips are one-time in-app purchases. They don't unlock anything and can't be restored. Prices come from the App Store in your currency.")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if jar.count > 0 {
                Label(jar.count == 1 ? "You've tipped once. Thank you!" : "You've tipped \(jar.count) times. Thank you!", systemImage: "heart")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.accentColor)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(Color.accentSoft, in: .rect(cornerRadius: 16))
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(.snappy, value: jar.count)
    }

    /// Screenshots (-screen tips) run without the App Store, so they show sample prices.
    private static var demo: Bool { Launch.screen == "tips" }

    private func demoPrice(_ id: String) -> String {
        guard Self.demo, let i = TipJar.ids.firstIndex(of: id) else { return "–" }
        return ["0,99 €", "2,99 €", "6,99 €"][i]
    }
}

/// An SF Symbol in a soft accent square (Eli: line icons, no emoji).
struct IconTile: View {
    var systemName: String
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.45, weight: .medium))
            .foregroundStyle(Color.accentColor)
            .frame(width: size, height: size)
            .background(Color.accentSoft, in: .rect(cornerRadius: size * 0.28))
            .accessibilityHidden(true)
    }
}
