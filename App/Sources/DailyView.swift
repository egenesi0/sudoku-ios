import SwiftUI
import SudokuEngine
import SudokuGame

/// The Daily tab. M2 shows today's challenge and the last week; the calendar comes in M3.
struct DailyView: View {
    var app: AppModel
    var router: Router

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                DailyCard(app: app, router: router)
                    .frame(maxWidth: .infinity)
                VStack(spacing: 0) {
                    ForEach(Array(lastWeek.enumerated()), id: \.offset) { k, key in
                        if k > 0 { Divider().overlay(Color.line) }
                        row(key)
                    }
                }
                .background(Color.card, in: .rect(cornerRadius: 22))
            }
            .padding(20)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .navigationTitle("Daily")
    }

    /// The six days before today, newest first.
    private var lastWeek: [String] {
        (1...6).compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: .now) }.map { DateKey.string(for: $0) }
    }

    private func row(_ key: String) -> some View {
        let result = app.records.daily[key]
        let date = Calendar.current.date(byAdding: .day, value: -(lastWeek.firstIndex(of: key)! + 1), to: .now)!
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                Text(Daily.level(for: key)?.title ?? "").font(.footnote).foregroundStyle(Color.textSecondary)
            }
            Spacer()
            if let result {
                Label(formatTime(result.time), systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color.accentColor)
            } else {
                Text("Not solved").foregroundStyle(Color.textSecondary)
            }
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 56)
        .accessibilityElement(children: .combine)
    }
}
