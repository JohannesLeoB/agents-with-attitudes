import Foundation
import AppKit

@MainActor
enum AttachmentStore {
    static var dir: URL = folder("Attachments")

    static func use(_ dataset: StashDataset) { dir = folder(dataset.attachments) }

    private static func folder(_ name: String) -> URL {
        let dir = AppPaths.supportDir.appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func add(from url: URL, position: Int) throws -> String {
        let name = "pos_\(position)_\(Int(Date().timeIntervalSince1970))_\(url.lastPathComponent)"
        try FileManager.default.copyItem(at: url, to: dir.appendingPathComponent(name))
        return name
    }

    static func url(for filename: String) -> URL { dir.appendingPathComponent(filename) }

    static func remove(_ filename: String) {
        try? FileManager.default.removeItem(at: url(for: filename))
    }

    @MainActor
    static func open(_ filename: String) { NSWorkspace.shared.open(url(for: filename)) }
}
