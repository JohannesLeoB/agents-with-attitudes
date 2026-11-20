import Core
import Foundation

public enum FolderSourceStore {
    public static let kind = "folder"
    public static let connector = "alfa_earth"
    public static let pictures = "Bilder"
    public static let files = "Anhänge"
    public static let settle: Duration = .milliseconds(800)

    public static var root: URL { EarthFolderStore.room(EarthFolderStore.datasets) }

    public static func folder(of link: DatasetLink) -> URL { root.appendingPathComponent(link.table, isDirectory: true) }

    public static func link(named name: String) -> DatasetLink {
        DatasetLink(kind: kind, connector: connector, space: EarthFolderStore.datasets, spaceName: EarthFolderStore.datasets, table: name, tableName: name)
    }

    public static func freeName(_ title: String, id: String) -> String {
        let base = FileName.safe(title, replacement: "-", fallback: "Datensatz")
        return FileName.unique(base) { !free(root.appendingPathComponent($0, isDirectory: true), id: id) }
    }

    public static func fingerprint(_ folder: URL) -> String? {
        let data = dataFiles(in: folder)
        guard !data.isEmpty else { return nil }
        var parts = data.map { $0.lastPathComponent + ":" + Fingerprint.of((try? Data(contentsOf: $0)) ?? Data()) }
        for sub in [pictures, files] {
            let inner = folder.appendingPathComponent(sub, isDirectory: true)
            let names = (try? FileManager.default.contentsOfDirectory(at: inner, includingPropertiesForKeys: [.fileSizeKey], options: .skipsHiddenFiles)) ?? []
            parts += names.filter { !$0.lastPathComponent.hasPrefix(".") }.map { sub + "/" + $0.lastPathComponent + ":" + String(size($0) ?? 0) }.sorted()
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
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try file.encoded().write(to: folder.appendingPathComponent(DatasetFile.name), options: .atomic)
    }

    @discardableResult
    public static func mirror(_ names: [String], from source: URL, to target: URL) -> Int {
        var copied = 0
        var failed: [String] = []
        for name in Set(names) where !name.isEmpty && !name.contains("/") {
            let from = source.appendingPathComponent(name)
            let to = target.appendingPathComponent(name)
            guard let wanted = size(from), !same(from, to, size: wanted) else { continue }
            let temp = target.appendingPathComponent("." + UUID().uuidString + "-" + name)
            do {
                try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
                try FileManager.default.copyItem(at: from, to: temp)
                if FileManager.default.fileExists(atPath: to.path) {
                    _ = try FileManager.default.replaceItemAt(to, withItemAt: temp)
                } else {
                    try FileManager.default.moveItem(at: temp, to: to)
                }
                copied += 1
            } catch {
                try? FileManager.default.removeItem(at: temp)
                failed.append(name)
            }
        }
        if !failed.isEmpty { Log.failure("MirrorUncopied", detail: failed.sorted().joined(separator: ", ")) }
        return copied
    }

    private static func same(_ from: URL, _ to: URL, size wanted: Int) -> Bool {
        guard size(to) == wanted else { return false }
        guard let source = modified(from), let held = modified(to) else { return true }
        return held >= source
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

    private static func modified(_ url: URL) -> Date? {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }
}
