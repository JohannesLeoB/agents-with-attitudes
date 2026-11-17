import Foundation
import AppKit

@MainActor
public enum AttachmentStore {
    public static var dir: URL = prepared(AppPaths.supportDir.appendingPathComponent("Attachments", isDirectory: true))

    public static func use(_ dataset: StashDataset, root: URL) { dir = prepared(StashSpace.folders(for: dataset, in: root).attachments) }

    private static func prepared(_ dir: URL) -> URL {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public static func add(from url: URL, position: Int) throws -> String {
        let name = "pos_\(position)_\(Int(Date().timeIntervalSince1970))_\(url.lastPathComponent)"
        try FileManager.default.copyItem(at: url, to: dir.appendingPathComponent(name))
        return name
    }

    public static func url(for filename: String) -> URL { dir.appendingPathComponent(filename) }

    public static func remove(_ filename: String) {
        try? FileManager.default.removeItem(at: url(for: filename))
    }

    @MainActor
    public static func open(_ filename: String) { NSWorkspace.shared.open(url(for: filename)) }
}
