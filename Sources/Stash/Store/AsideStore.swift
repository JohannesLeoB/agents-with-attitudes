import Core
import Foundation

@MainActor
public struct AsideStore {
    public let folder: URL

    public init(beside attachments: URL) {
        folder = attachments.deletingLastPathComponent().appendingPathComponent(Self.name, isDirectory: true)
    }

    public func keep(_ rows: DatasetRows, position: Int) -> URL? {
        let url = folder.appendingPathComponent("pos_" + String(position) + "_" + Format.isoString(Date()).replacingOccurrences(of: ":", with: "-") + ".json")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys]).write(to: url, options: .atomic)
            return url
        } catch {
            Log.failure("AsideUnwritten", detail: String(describing: error))
            return nil
        }
    }

    public func move(_ file: String, from source: URL) throws {
        let from = source.appendingPathComponent(file)
        guard FileManager.default.fileExists(atPath: from.path) else { return }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: from, to: folder.appendingPathComponent(file))
    }

    public func move(_ file: String, to target: URL) throws {
        let from = folder.appendingPathComponent(file)
        guard FileManager.default.fileExists(atPath: from.path) else { return }
        try FileManager.default.moveItem(at: from, to: target.appendingPathComponent(file))
    }

    public func drop(_ note: URL?) {
        guard let note else { return }
        try? FileManager.default.removeItem(at: note)
    }

    static let name = "aside"
}
