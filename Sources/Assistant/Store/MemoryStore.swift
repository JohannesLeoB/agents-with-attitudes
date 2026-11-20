import Core
import Foundation

public struct MemoryStore: Sendable {
    public static let folderName = "Ged\u{00E4}chtnis"
    static let indexName = "MEMORY.md"
    static let fileExtension = "md"

    private let folder: @Sendable () -> URL

    public init(earth: @escaping @Sendable () -> URL = { EarthFolderStore.folder() }) {
        folder = {
            earth().appendingPathComponent(EarthFolderStore.assistant, isDirectory: true)
                .appendingPathComponent(MemoryStore.folderName, isDirectory: true)
        }
    }

    public func prepare() {
        try? FileManager.default.createDirectory(at: folder(), withIntermediateDirectories: true)
    }

    func index() -> String {
        (try? stored()) ?? ""
    }

    private func stored() throws -> String {
        let url = folder().appendingPathComponent(Self.indexName)
        guard FileManager.default.fileExists(atPath: url.path) else { return "" }
        guard let text = String(data: try Data(contentsOf: url), encoding: .utf8) else {
            throw CocoaError(.fileReadInapplicableStringEncoding, userInfo: [NSFilePathErrorKey: url.path])
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public func remember(_ name: String, fact: String) throws -> String {
        let file = Self.fileName(name)
        let folder = folder()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("# \(name)\n\n\(fact)\n".utf8).write(to: folder.appendingPathComponent(file), options: .atomic)
        let line = "- [\(name)](\(file)) \u{2014} " + fact.components(separatedBy: .newlines).joined(separator: " ")
        var lines = try indexLines().filter { Self.points($0, to: file) == false }
        lines.append(line)
        try writeIndex(lines)
        return file
    }

    func forget(_ name: String) throws -> Bool {
        let file = Self.fileName(name)
        let folder = folder()
        let url = folder.appendingPathComponent(file)
        let lines = try indexLines()
        let kept = lines.filter { Self.points($0, to: file) == false }
        let exists = FileManager.default.fileExists(atPath: url.path)
        guard exists || kept.count != lines.count else { return false }
        if exists { try FileManager.default.trashItem(at: url, resultingItemURL: nil) }
        try writeIndex(kept)
        return true
    }

    private func indexLines() throws -> [String] {
        try stored().components(separatedBy: "\n").filter { $0.trimmingCharacters(in: .whitespaces).isEmpty == false }
    }

    private func writeIndex(_ lines: [String]) throws {
        let text = lines.isEmpty ? "" : lines.joined(separator: "\n") + "\n"
        try Data(text.utf8).write(to: folder().appendingPathComponent(Self.indexName), options: .atomic)
    }

    static func points(_ line: String, to file: String) -> Bool {
        line.contains("](\(file))")
    }

    static func fileName(_ name: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let words = name.lowercased().components(separatedBy: allowed.inverted).filter { $0.isEmpty == false }
        let stem = words.isEmpty ? "fact" : words.joined(separator: "-")
        let file = stem + "." + fileExtension
        return file.caseInsensitiveCompare(indexName) == .orderedSame ? stem + "-fact." + fileExtension : file
    }
}
