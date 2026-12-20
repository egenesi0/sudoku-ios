import SwiftUI
import SudokuEngine
import SudokuGame

// Locked levels, as on Android (rules in SudokuGame/Unlocks.swift): the level menus show a locked
// level with how far along it is, a win that opens one shows its trophy, and the Trophies page
// lists the four level trophies.

extension Level {
    /// The level trophy's colour, darker for the harder levels (as the Game Center art).
    var medalColor: Color {
        switch self {
        case .easy, .medium, .hard: Color(red: 0x7b / 255, green: 0x8f / 255, blue: 0xf0 / 255)
        case .expert: Color(red: 0x5a / 255, green: 0x6f / 255, blue: 0xe0 / 255)
        case .master: Color(red: 0x45 / 255, green: 0x55 / 255, blue: 0xc4 / 255)
        case .extreme: Color(red: 0x2f / 255, green: 0x3c / 255, blue: 0x99 / 255)
        }
    }
}

/// A locked level in a menu: greyed out, with a lock and the wins it still needs.
struct LockedLevelItem: View {
    var level: Level
    var records: Records

    var body: some View {
        if let rule = Unlocks.rule(level) {
            Button {} label: {
                Label(level.title, systemImage: "lock.fill")
                Text("\(Unlocks.progress(level, records)) of \(rule.wins) \(rule.after.title) wins")
            }
            .disabled(true)
        }
    }
}

/// A level's trophy: a medal on the level's colour, or a lock while it is still locked.
struct LevelMedal: View {
    var level: Level
    var earned: Bool
    var size: CGFloat = 56

    var body: some View {
        ZStack {
            Circle().fill(earned ? AnyShapeStyle(level.medalColor.gradient) : AnyShapeStyle(Color.card2))
            Circle().strokeBorder(.white.opacity(earned ? 0.45 : 0), lineWidth: size * 0.03).padding(size * 0.1)
            Image(systemName: earned ? "medal.fill" : "lock.fill")
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(earned ? Color.white : Color.textSecondary)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The level trophies on the Trophies page: earned ones with their day, locked ones with progress.
struct LevelTrophies: View {
    var records: Records

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow("Level trophies", color: .textSecondary).padding(.top, 10)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Unlocks.lockable, id: \.self) { lv in
                    card(lv)
                }
            }
        }
    }

    private func card(_ lv: Level) -> some View {
        let day = records.trophies[lv.rawValue]
        let rule = Unlocks.rule(lv)
        return VStack(alignment: .leading, spacing: 8) {
            LevelMedal(level: lv, earned: day != nil, size: 48)
            Text(lv.title).font(.headline)
            if let day {
                Text("Unlocked \(DailyMonth.longDate(day))")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
            } else if let rule {
                let have = Unlocks.progress(lv, records)
                Text("Win \(rule.wins) \(rule.after.title) games")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                ProgressView(value: Double(have), total: Double(rule.wins)).tint(Color.accentColor)
                Text("\(have) of \(rule.wins)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .padding(16)
        .background(Color.card, in: .rect(cornerRadius: 22))
        .accessibilityElement(children: .combine)
    }
}

/// "New trophy" (Android's card over the win screen): one per level a win opened.
struct UnlockSheet: View {
    var level: Level
    var onDone: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            LevelMedal(level: level, earned: true, size: 96)
                .padding(.top, 8)
            Eyebrow("New trophy")
            Text(level.title)
                .font(.syne(.extraBold, size: 34, relativeTo: .largeTitle))
            Text("You unlocked \(level.title). Every level you unlock earns a trophy.")
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onDone) {
                Text("Great!")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.glassProminent)
            .padding(.top, 6)
        }
        .padding(24)
        .sensoryFeedback(.success, trigger: level)
    }
}
