import Foundation
import AppKit

@MainActor
enum AttachmentStore {
    static var dir: URL = prepared(AppPaths.supportDir.appendingPathComponent("Attachments", isDirectory: true))

    static func use(_ dataset: StashDataset, root: URL) { dir = prepared(StashSpace.folders(for: dataset, in: root).attachments) }

    private static func prepared(_ dir: URL) -> URL {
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
