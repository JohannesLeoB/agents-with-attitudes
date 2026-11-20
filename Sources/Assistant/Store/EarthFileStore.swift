import Core
import Darwin
import Foundation

public struct EarthFileStore: Sendable {
    struct Lines: Equatable, Sendable {
        let text: String
        let first: Int
        let total: Int
    }

    struct Hit: Equatable, Sendable {
        let path: String
        let line: Int
        let text: String
    }

    private let root: @Sendable () -> URL

    public init(root: @escaping @Sendable () -> URL = { EarthFolderStore.folder() }) {
        self.root = root
    }

    var base: URL { Self.resolved(root()) }

    public func url(_ path: String) throws(EarthFileFailure) -> URL {
        let base = base
        let expanded = (path.trimmingCharacters(in: .whitespacesAndNewlines) as NSString).expandingTildeInPath
        let target = Self.resolved(URL(fileURLWithPath: expanded, relativeTo: base))
        guard target.path == base.path || target.path.hasPrefix(base.path + "/") else { throw .outside(path) }
        return target
    }

    static func resolved(_ url: URL) -> URL {
        var existing = url.standardizedFileURL
        var rest: [String] = []
        while (try? FileManager.default.attributesOfItem(atPath: existing.path)) == nil, existing.pathComponents.count > 1 {
            rest.insert(existing.lastPathComponent, at: 0)
            existing.deleteLastPathComponent()
        }
        return rest.reduce(existing.resolvingSymlinksInPath()) { $0.appendingPathComponent($1) }
    }

    func relative(_ url: URL) -> String {
        let base = base.path
        let path = Self.resolved(url).path
        guard path.hasPrefix(base + "/") else { return path == base ? "." : path }
        return String(path.dropFirst(base.count + 1))
    }

    func read(_ path: String, offset: Int?, limit: Int?) throws(EarthFileFailure) -> Lines {
        let text = try content(url(path), path: path)
        let lines = text.components(separatedBy: "\n")
        let first = max(1, offset ?? 1)
        let start = min(lines.count, first - 1)
        let end = limit.map { min(lines.count, start + max(0, $0)) } ?? lines.count
        return Lines(text: lines[start..<end].joined(separator: "\n"), first: first, total: lines.count)
    }

    func write(_ path: String, text: String) throws(EarthFileFailure) -> Bool {
        try write(path, data: Data(text.utf8))
    }

    public func write(_ path: String, data: Data) throws(EarthFileFailure) -> Bool {
        let target = try url(path)
        var folder: ObjCBool = false
        let existed = FileManager.default.fileExists(atPath: target.path, isDirectory: &folder)
        if folder.boolValue { throw .folder(path) }
        do {
            try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: target, options: .atomic)
        } catch {
            throw .failed(error.localizedDescription)
        }
        return existed == false
    }

    func data(_ path: String) throws(EarthFileFailure) -> Data {
        let target = try url(path)
        guard Self.isFolder(target) == false else { throw .folder(path) }
        guard let data = FileManager.default.contents(atPath: target.path) else { throw .missing(path) }
        return data
    }

    func edit(_ path: String, old: String, new: String, all: Bool) throws(EarthFileFailure) -> Int {
        let target = try url(path)
        let text = try content(target, path: path)
        let count = old.isEmpty ? 0 : text.components(separatedBy: old).count - 1
        if count == 0 { throw .unmatched(path) }
        if count > 1, all == false { throw .ambiguous(path, count) }
        let changed: String
        if all {
            changed = text.replacingOccurrences(of: old, with: new)
        } else if let range = text.range(of: old) {
            changed = text.replacingCharacters(in: range, with: new)
        } else {
            throw .unmatched(path)
        }
        do {
            try Data(changed.utf8).write(to: target, options: .atomic)
        } catch {
            throw .failed(error.localizedDescription)
        }
        return all ? count : 1
    }

    func list(_ path: String, deep: Bool) throws(EarthFileFailure) -> [String] {
        let folder = try url(path.isEmpty ? "." : path)
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isFolder) else { throw .missing(path) }
        guard isFolder.boolValue else { return [relative(folder)] }
        return entries(in: folder, deep: deep).map { url in
            relative(url) + (Self.isFolder(url) ? "/" : "")
        }.sorted()
    }

    func grep(_ pattern: String, in path: String, glob: String?) throws(EarthFileFailure) -> [Hit] {
        let expression: NSRegularExpression
        do {
            expression = try NSRegularExpression(pattern: pattern)
        } catch {
            throw .badPattern(pattern)
        }
        let start = try url(path.isEmpty ? "." : path)
        guard FileManager.default.fileExists(atPath: start.path) else { throw .missing(path) }
        let files = Self.isFolder(start) ? entries(in: start, deep: true).filter { Self.isFolder($0) == false } : [start]
        var hits: [Hit] = []
        for file in files {
            if let glob, fnmatch(glob, file.lastPathComponent, 0) != 0 { continue }
            guard let data = try? Data(contentsOf: file), let text = String(data: data, encoding: .utf8) else { continue }
            for (index, line) in text.components(separatedBy: "\n").enumerated() {
                let range = NSRange(line.startIndex..<line.endIndex, in: line)
                guard expression.firstMatch(in: line, range: range) != nil else { continue }
                hits.append(Hit(path: relative(file), line: index + 1, text: line))
            }
        }
        return hits
    }

    private func content(_ target: URL, path: String) throws(EarthFileFailure) -> String {
        if Self.isFolder(target) { throw .folder(path) }
        guard let data = FileManager.default.contents(atPath: target.path) else { throw .missing(path) }
        guard let text = String(data: data, encoding: .utf8) else { throw .unreadable(path) }
        return text
    }

    private func entries(in folder: URL, deep: Bool) -> [URL] {
        let options: FileManager.DirectoryEnumerationOptions = deep
            ? [.skipsHiddenFiles] : [.skipsHiddenFiles, .skipsSubdirectoryDescendants]
        guard let walker = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: options) else {
            return []
        }
        return walker.compactMap { $0 as? URL }
    }

    static func isFolder(_ url: URL) -> Bool {
        var folder: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &folder) && folder.boolValue
    }
}
