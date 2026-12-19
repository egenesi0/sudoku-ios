// Backup.swift
// The progress file of the web game's Settings > Your data (store.js exportAll / importAll):
// {"app": "sudoku", "version": 1, "data": {"sudoku:<name>": "<the saved JSON string>", ...}}.
// A file exported here opens in the web and Android game, and theirs open here.

import Foundation

public enum Backup {
    public static let prefix = "sudoku:"

    /// The file for these saved values (keys with the "sudoku:" prefix; others are left out).
    public static func file(_ values: [String: String]) -> Data {
        let data = values.filter { $0.key.hasPrefix(prefix) }
        let object: [String: Any] = ["app": "sudoku", "version": 1, "data": data]
        return (try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])) ?? Data()
    }

    /// The saved values in a progress file, or nil if it isn't one. As in the web game, only
    /// "sudoku:" keys with string values count.
    public static func values(in file: Data) -> [String: String]? {
        guard let object = try? JSONSerialization.jsonObject(with: file) as? [String: Any],
              object["app"] as? String == "sudoku",
              let data = object["data"] as? [String: Any] else { return nil }
        var out: [String: String] = [:]
        for (k, v) in data where k.hasPrefix(prefix) {
            if let s = v as? String { out[k] = s }
        }
        return out
    }
}
