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

    public func remove(_ filename: String) {
        try? FileManager.default.removeItem(at: url(of: filename))
    }

    public func open(_ filename: String) { NSWorkspace.shared.open(url(of: filename)) }
}
