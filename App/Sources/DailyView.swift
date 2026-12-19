import SwiftUI
import SudokuEngine
import SudokuGame

/// The Daily tab (mockup ios-16): a month calendar of the daily puzzles, with the solved days
/// ticked, and the chosen day's card with its level, how it went and Play / Continue / Play again.
/// Same rules as the web game's renderDaily: days from 2025-01-01 up to today can be played.
struct DailyView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var app: AppModel
    var router: Router
    @State private var month = DailyMonth(containing: .now)
    @State private var selected = DateKey.today
    @State private var confirm = false
    @State private var direction: Edge = .trailing

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Daily")
                    .font(.syne(.extraBold, size: 44, relativeTo: .largeTitle))
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 8)
                calendar
                dayCard
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("Play this daily?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Play daily", role: .destructive) { router.playDaily(selected) }
        } message: {
            Text("Your current game will be lost.")
        }
    }

    // MARK: Calendar

    private var calendar: some View {
        VStack(spacing: 14) {
            HStack {
                Button("Previous month", systemImage: "chevron.left") { step(-1) }
                    .disabled(!month.hasPrevious)
                Spacer()
                Text(month.title)
                    .font(.headline)
                    .contentTransition(.opacity)
                Spacer()
                Button("Next month", systemImage: "chevron.right") { step(1) }
                    .disabled(!month.hasNext)
            }
            .labelStyle(.iconOnly)
            .font(.headline)
            .buttonStyle(.borderless)

            let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(month.weekdaySymbols.enumerated()), id: \.offset) { _, s in
                    Text(s).font(.footnote.weight(.medium)).foregroundStyle(Color.textSecondary)
                }
            }
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(0..<month.offset, id: \.self) { _ in Color.clear.frame(height: 1) }
                ForEach(month.days, id: \.self) { key in
                    DayCell(day: Int(key.suffix(2)) ?? 0,
                            state: state(of: key),
                            isSelected: key == selected,
                            isToday: key == app.today)
                        .onTapGesture {
                            guard month.isPlayable(key) else { return }
                            selected = key
                            Feedback.shared.play(.select)
                        }
                        .accessibilityElement()
                        .accessibilityLabel(DailyMonth.longDate(key))
                        .accessibilityValue(accessibilityValue(key))
                        .accessibilityAddTraits(key == selected ? [.isButton, .isSelected] : .isButton)
                }
            }
            .id(month.first)
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: direction).combined(with: .opacity), removal: .opacity))

            HStack(spacing: 6) {
                Image(systemName: "checkmark")
                Text("Solved · \(solvedCount) of \(month.playableCount) this month")
            }
            .font(.subheadline)
            .foregroundStyle(Color.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(18)
        .background(Color.card, in: .rect(cornerRadius: 28))
        .clipped()
    }

    private func step(_ k: Int) {
        direction = k > 0 ? .trailing : .leading
        withAnimation(.snappy(duration: 0.3)) {
            month = month.adding(k)
            selected = month.defaultSelection
        }
        Feedback.shared.play(.select)
    }

    private var solvedCount: Int { month.days.filter { app.records.daily[$0] != nil }.count }

    private func state(of key: String) -> DayCell.State {
        if !month.isPlayable(key) { return .locked }
        if app.records.daily[key] != nil { return .solved }
        if app.dailyInProgress(key) != nil { return .going }
        return .open
    }

    private func accessibilityValue(_ key: String) -> LocalizedStringKey {
        switch state(of: key) {
        case .solved: "solved"
        case .going: "in progress"
        case .locked: "not available"
        case .open: "not played"
        }
    }

    // MARK: The selected day

    private var dayCard: some View {
        let key = selected
        let level = Daily.level(for: key) ?? .easy
        let result = app.records.daily[key]
        let going = app.dailyInProgress(key)
        return VStack(alignment: .leading, spacing: 6) {
            Eyebrow(DailyMonth.longDate(key))
            Text(level.title)
                .font(.syne(.extraBold, size: 28, relativeTo: .title))
            Group {
                if let result {
                    Label("Solved · \(formatTime(result.time)) · \(formatNumber(result.score)) points", systemImage: "checkmark.circle.fill")
                } else if let going {
                    Text("In progress · \(formatTime(going.time))")
                } else {
                    Text("Not played yet")
                }
            }
            .font(.subheadline)
            .foregroundStyle(result != nil ? Color.accentColor : Color.textSecondary)

            Button {
                if going != nil { router.playDaily(key) }
                else if app.wouldReplace(daily: true, date: key) { confirm = true }
                else { router.playDaily(key) }
            } label: {
                Text(result != nil ? "Play again" : going != nil ? "Continue" : "Play")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.roundedRectangle(radius: 18))
            .padding(.top, 10)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: .rect(cornerRadius: 28))
        .animation(.snappy(duration: 0.2), value: selected)
    }
}

/// One day of the calendar: solved days in a soft accent square with a tick, today in accent.
private struct DayCell: View {
    enum State { case open, solved, going, locked }

    var day: Int
    var state: State
    var isSelected: Bool
    var isToday: Bool

    var body: some View {
        Text("\(day)")
            .font(.body.monospacedDigit().weight(isToday || isSelected ? .semibold : .regular))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background(background, in: .rect(cornerRadius: 12))
            .overlay {
                if isSelected && !isToday {
                    RoundedRectangle(cornerRadius: 12).strokeBorder(Color.accentColor, lineWidth: 2)
                }
            }
            .overlay(alignment: .topTrailing) {
                if state == .solved {
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .heavy))
                        .foregroundStyle(isToday ? Color.onAccent : Color.accentColor)
                        .padding(4)
                } else if state == .going {
                    Circle().fill(Color.accentColor).frame(width: 5, height: 5).padding(5)
                }
            }
            .contentShape(.rect)
    }

    private var foreground: Color {
        if isToday { return .onAccent }
        if state == .locked { return .textSecondary.opacity(0.45) }
        return .primary
    }

    private var background: Color {
        if isToday { return .accentColor }
        if state == .solved { return .accentSoft }
        return .clear
    }
}

/// A month of the daily calendar.
struct DailyMonth: Equatable {
    /// The first day of the month.
    let first: Date
    private static var calendar: Calendar {
        var c = Calendar.current
        c.firstWeekday = 2 // Monday first, as the web game
        return c
    }
    static let start = Daily.start

    init(containing date: Date) {
        let c = Self.calendar
        first = c.date(from: c.dateComponents([.year, .month], from: date)) ?? date
    }

    func adding(_ months: Int) -> DailyMonth {
        DailyMonth(containing: Self.calendar.date(byAdding: .month, value: months, to: first) ?? first)
    }

    var title: String { first.formatted(.dateTime.month(.wide).year()) }

    /// Empty cells before the 1st (Monday first).
    var offset: Int { (Self.calendar.component(.weekday, from: first) + 5) % 7 }

    var days: [String] {
        let c = Self.calendar
        let n = c.range(of: .day, in: .month, for: first)?.count ?? 30
        return (0..<n).compactMap { c.date(byAdding: .day, value: $0, to: first) }.map { DateKey.string(for: $0) }
    }

    var weekdaySymbols: [String] {
        let s = Self.calendar.veryShortStandaloneWeekdaySymbols // Sunday first
        return Array(s[1...]) + [s[0]]
    }

    func isPlayable(_ key: String) -> Bool { key >= Self.start && key <= DateKey.today }

    var playableCount: Int { days.filter(isPlayable).count }

    var hasPrevious: Bool { DateKey.string(for: first) > Self.start }
    var hasNext: Bool { adding(1).first <= .now }

    /// Today in the current month, else the month's last playable day.
    var defaultSelection: String {
        let d = days
        if d.contains(DateKey.today) { return DateKey.today }
        return d.last(where: isPlayable) ?? d.first ?? DateKey.today
    }

    static func longDate(_ key: String) -> String {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, let date = Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return key }
        return date.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }
}
