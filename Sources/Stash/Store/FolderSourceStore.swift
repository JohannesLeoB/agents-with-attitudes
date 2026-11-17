import Core
import Foundation

public enum FolderSourceStore {
    public static let kind = "folder"
    public static let inlet = "alfa_earth"
    public static let pictures = "Bilder"
    public static let files = "Anhänge"
    public static let settle: Duration = .milliseconds(800)

    public static var root: URL { EarthFolderStore.room(EarthFolderStore.datasets) }

    public static func folder(of link: DatasetLink) -> URL { root.appendingPathComponent(link.table, isDirectory: true) }

    public static func link(named name: String) -> DatasetLink {
        DatasetLink(kind: kind, inlet: inlet, space: EarthFolderStore.datasets, spaceName: EarthFolderStore.datasets, table: name, tableName: name)
    }

    public static func freeName(_ title: String, id: String) -> String {
        let cleaned = title.components(separatedBy: CharacterSet(charactersIn: "/:")).joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
        let base = cleaned.isEmpty ? "Datensatz" : cleaned
        var name = base
        var number = 2
        while !free(root.appendingPathComponent(name, isDirectory: true), id: id) {
            name = base + " " + String(number)
            number += 1
        }
        return name
    }

    public static func fingerprint(_ folder: URL) -> String? {
        let data = dataFiles(in: folder)
        guard !data.isEmpty else { return nil }
        var parts = data.map { $0.lastPathComponent + ":" + Fingerprint.of((try? Data(contentsOf: $0)) ?? Data()) }
        for sub in [pictures, files] {
            let inner = folder.appendingPathComponent(sub, isDirectory: true)
            let names = (try? FileManager.default.contentsOfDirectory(at: inner, includingPropertiesForKeys: [.fileSizeKey])) ?? []
            parts += names.map { sub + "/" + $0.lastPathComponent + ":" + String(size($0) ?? 0) }.sorted()
        }
        return Fingerprint.of(parts)
    }

    public static func read(_ folder: URL) throws -> DatasetFile {
        let main = folder.appendingPathComponent(DatasetFile.name)
        if FileManager.default.fileExists(atPath: main.path) {
            return try JSONDecoder().decode(DatasetFile.self, from: Data(contentsOf: main))
        }
        let loose = dataFiles(in: folder)
        guard !loose.isEmpty else { throw SourceFailure.notFound }
        var rows: [[String: String]] = []
        for file in loose { rows += try looseRows(file) }
        var next = (rows.compactMap { Int($0["Pos"] ?? "") }.max() ?? 0) + 1
        let numbered = rows.map { row -> [String: String] in
            guard Int(row["Pos"] ?? "") == nil else { return row }
            var row = row
            row["Pos"] = String(next)
            next += 1
            return row
        }
        return DatasetFile(format: DatasetFile.loose, id: "", area: "", title: folder.lastPathComponent,
                           tables: [DatasetTable.items.rawValue: numbered])
    }

    public static func write(_ file: DatasetFile, to folder: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try encoder.encode(file).write(to: folder.appendingPathComponent(DatasetFile.name), options: .atomic)
    }

    @discardableResult
    public static func mirror(_ names: [String], from source: URL, to target: URL) -> Int {
        var copied = 0
        for name in Set(names) where !name.isEmpty && !name.contains("/") {
            let from = source.appendingPathComponent(name)
            let to = target.appendingPathComponent(name)
            guard let wanted = size(from), size(to) != wanted else { continue }
            try? FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
            try? FileManager.default.removeItem(at: to)
            if (try? FileManager.default.copyItem(at: from, to: to)) != nil { copied += 1 }
        }
        return copied
    }

    public static func missing(_ names: [String], in folder: URL, present source: URL) -> [String] {
        Set(names).filter { name in
            !name.isEmpty && !name.contains("/") && size(source.appendingPathComponent(name)) != nil && size(folder.appendingPathComponent(name)) == nil
        }.sorted()
    }

    private static func free(_ folder: URL, id: String) -> Bool {
        guard FileManager.default.fileExists(atPath: folder.path) else { return true }
        if let file = try? read(folder), file.id == id { return true }
        let entries = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return entries.allSatisfy { $0.hasPrefix(".") }
    }

    private static func dataFiles(in folder: URL) -> [URL] {
        let main = folder.appendingPathComponent(DatasetFile.name)
        if FileManager.default.fileExists(atPath: main.path) { return [main] }
        let entries = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return entries.filter { ["csv", "json"].contains($0.pathExtension.lowercased()) && !$0.lastPathComponent.hasPrefix(".") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    private static func looseRows(_ file: URL) throws -> [[String: String]] {
        if file.pathExtension.lowercased() == "csv" {
            guard let text = try? String(contentsOf: file, encoding: .utf8) else { throw SourceFailure.unreadable(file.lastPathComponent) }
            return CSV.parseRecords(text)
        }
        guard let object = try? JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [[String: Any]] else {
            throw SourceFailure.unreadable(file.lastPathComponent)
        }
        return object.map { entry in
            entry.mapValues { value in
                if value is NSNull { return "" }
                return value as? String ?? "\(value)"
            }
        }
    }

    private static func size(_ url: URL) -> Int? {
        (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize
    }
}
