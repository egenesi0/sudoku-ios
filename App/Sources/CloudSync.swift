import Foundation
import SudokuEngine
import SudokuGame

/// iCloud sync through NSUbiquitousKeyValueStore: the same data on every device signed in to the
/// same Apple Account. The merge rules live in SudokuGame/Sync.swift:
/// settings, appearance and the game in progress go to the newest copy; stats, history and
/// dailies are merged so no device's games are lost.
///
/// iCloud keys: "settings", "game", "appearance" hold a Stamped<String> as JSON (the value is the
/// same JSON string as the local sudoku:* key); "stats", "history", "daily" hold the plain JSON,
/// "trophies" the unlocked levels, "statsReset" the time of the last Reset statistics.
extension AppModel {
    static let cloudEnabledKey = "icloud.on"
    /// The names whose newest copy wins, with a local "sync.m.<name>" time.
    static let stampedNames: Set<String> = ["settings", "game", "appearance"]

    /// Sync is on unless turned off in Settings.
    static var cloudEnabled: Bool { UserDefaults.standard.object(forKey: cloudEnabledKey) as? Bool ?? true }

    /// Signed in to iCloud (with iCloud Drive / app data allowed for Sudoku).
    static var cloudAvailable: Bool { FileManager.default.ubiquityIdentityToken != nil }

    // MARK: On / off

    func setCloud(enabled: Bool) {
        if enabled {
            guard cloud == nil else { return }
            let kvs = NSUbiquitousKeyValueStore.default
            cloud = kvs
            cloudObserver = NotificationCenter.default.addObserver(
                forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: kvs, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.syncCloud() }
            }
            kvs.synchronize()
            syncCloud()
        } else {
            if let o = cloudObserver { NotificationCenter.default.removeObserver(o) }
            cloudObserver = nil
            cloud = nil
        }
    }

    /// Takes in what iCloud has, then sends back whatever this device has that iCloud lacks.
    func syncCloud() {
        guard let kvs = cloud else { return }
        applyingCloud = true

        if let remote = stamped(kvs, "settings"), remote.m > stamp("settings") {
            if let s: GameSettings = remote.value.flatMap(Self.decode) { settings = s }
            setStamp("settings", remote.m)
        }
        if let remote = stamped(kvs, "game"), remote.m > stamp("game") {
            update(remote.value.flatMap(Self.decode))
            setStamp("game", remote.m)
        }
        if let remote = stamped(kvs, "appearance"), remote.m > stamp("appearance") {
            defaults.set(remote.value ?? "system", forKey: "appearance")
            setStamp("appearance", remote.m)
        }
        var merged = records.merged(with: remoteRecords(kvs))
        Unlocks.grant(&merged, today: today)
        if merged != records {
            records = merged
            saveRecords()
            rescheduleReminders()
        }

        applyingCloud = false
        for name in Self.stampedNames { pushStamped(name) }
        pushRecords()
    }

    /// The appearance changed in Settings (it lives in @AppStorage, not in the model).
    func appearanceChanged() {
        guard !applyingCloud else { return }
        setStamp("appearance", Records.now())
        pushStamped("appearance")
    }

    // MARK: Sending

    /// Sends a newest-wins value if this device's copy is newer than iCloud's.
    func pushStamped(_ name: String) {
        guard let kvs = cloud else { return }
        let mine = stamp(name)
        guard mine > 0, mine > (stamped(kvs, name)?.m ?? 0) else { return }
        let value = name == "appearance" ? defaults.string(forKey: "appearance") : defaults.string(forKey: "sudoku:" + name)
        guard let data = try? JSONEncoder().encode(Stamped(value, at: mine)) else { return }
        kvs.set(String(decoding: data, as: UTF8.self), forKey: name)
    }

    /// Sends stats, history and dailies, merged with iCloud's so another device's games stay.
    func pushRecords() {
        guard let kvs = cloud else { return }
        let remote = remoteRecords(kvs)
        let merged = records.merged(with: remote)
        guard merged != remote else { return }
        put(kvs, "stats", merged.statsByName)
        put(kvs, "history", merged.history)
        put(kvs, "daily", merged.daily)
        put(kvs, "trophies", merged.trophies)
        kvs.set(merged.resetAt, forKey: "statsReset")
    }

    // MARK: Stamps

    func stamp(_ name: String) -> Double { defaults.double(forKey: "sync.m." + name) }
    func setStamp(_ name: String, _ m: Double) { defaults.set(m, forKey: "sync.m." + name) }

    /// Values saved before sync existed (or brought over from 1.x) count as changed now, so a
    /// device that has them doesn't take an empty copy from iCloud instead.
    func stampExisting() {
        let now = Records.now()
        for name in ["settings", "game"] where stamp(name) == 0 && defaults.object(forKey: "sudoku:" + name) != nil {
            setStamp(name, now)
        }
        if stamp("appearance") == 0 && defaults.object(forKey: "appearance") != nil { setStamp("appearance", now) }
    }

    // MARK: Reading

    private func stamped(_ kvs: NSUbiquitousKeyValueStore, _ name: String) -> Stamped<String>? {
        kvs.string(forKey: name).flatMap(Self.decode)
    }

    private func remoteRecords(_ kvs: NSUbiquitousKeyValueStore) -> Records {
        let stats: [String: LevelStats] = kvs.string(forKey: "stats").flatMap(Self.decode) ?? [:]
        let history: [HistoryEntry] = kvs.string(forKey: "history").flatMap(Self.decode) ?? []
        let daily: [String: DailyResult] = kvs.string(forKey: "daily").flatMap(Self.decode) ?? [:]
        return Records(stats: stats, history: history, daily: daily, resetAt: kvs.double(forKey: "statsReset"),
                       trophies: kvs.string(forKey: "trophies").flatMap(Self.decode) ?? [:])
    }

    private func put<T: Encodable>(_ kvs: NSUbiquitousKeyValueStore, _ key: String, _ value: T) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        kvs.set(String(decoding: data, as: UTF8.self), forKey: key)
    }

    static func decode<T: Decodable>(_ s: String) -> T? {
        try? JSONDecoder().decode(T.self, from: Data(s.utf8))
    }
}
