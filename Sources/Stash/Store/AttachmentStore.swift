import AppKit
import Foundation

@MainActor
public struct AttachmentStore {
    public let folder: URL

    public init(folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        self.folder = folder
    }

    public func add(from source: URL, position: Int) throws -> String {
        let name = "pos_\(position)_\(Int(Date().timeIntervalSince1970))_\(source.lastPathComponent)"
        try FileManager.default.copyItem(at: source, to: url(of: name))
        return name
    }

    public func url(of filename: String) -> URL { folder.appendingPathComponent(filename) }

    public func remove(_ filename: String) throws {
        let file = url(of: filename)
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        try FileManager.default.removeItem(at: file)
    }

    public func open(_ filename: String) -> Bool {
        let file = url(of: filename)
        return FileManager.default.fileExists(atPath: file.path) && NSWorkspace.shared.open(file)
    }
}
