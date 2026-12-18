import SwiftUI

/// How to play, in four pages (the web game's rules r1-r5). Shown once on first launch and
/// again from Settings. Asks for nothing: the reminder asks for notifications later, in Settings.
struct OnboardingView: View {
    var onDone: () -> Void
    @State private var page = 0

    private struct Page {
        var icon: String
        var title: LocalizedStringKey
        var text: LocalizedStringKey
    }

    private let pages: [Page] = [
        Page(icon: "square.grid.3x3", title: "Fill the grid",
             text: "Put the numbers 1 to 9 in every row, column and 3×3 box, each one once."),
        Page(icon: "hand.tap", title: "Tap, then a number",
             text: "Tap a cell, then a number. Turn on Notes to jot down the numbers a cell could still take."),
        Page(icon: "lock", title: "Lock a number",
             text: "Hold a number to lock it: every empty cell you tap gets that number. Tap it again to unlock."),
        Page(icon: "lightbulb", title: "Logic, not luck",
             text: "Every puzzle has one solution you can reach without guessing. Stuck? A hint shows the next step and why."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                if page < pages.count - 1 {
                    Button("Skip", action: onDone)
                        .buttonStyle(.glass)
                }
            }
            .frame(minHeight: 44)
            .padding(.horizontal, 20)

            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { i in
                    pageView(pages[i]).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack(spacing: 8) {
                ForEach(pages.indices, id: \.self) { i in
                    Capsule()
                        .fill(i == page ? Color.accentColor : Color.line)
                        .frame(width: i == page ? 22 : 8, height: 8)
                }
            }
            .animation(.snappy, value: page)
            .accessibilityElement()
            .accessibilityLabel(Text("Page \(page + 1) of \(pages.count)"))
            .padding(.bottom, 20)

            Button {
                if page < pages.count - 1 { withAnimation { page += 1 } } else { onDone() }
            } label: {
                Text(page < pages.count - 1 ? "Next" : "Start playing")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.glassProminent)
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
        }
        .background(Color.appBackground.ignoresSafeArea())
    }

    private func pageView(_ p: Page) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer(minLength: 0)
            IconTile(systemName: p.icon, size: 72)
            Text(p.title)
                .font(.syne(.extraBold, size: 34, relativeTo: .largeTitle))
                .fixedSize(horizontal: false, vertical: true)
            Text(p.text)
                .font(.title3)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
