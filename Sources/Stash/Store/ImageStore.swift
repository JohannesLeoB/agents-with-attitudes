import AppKit
import Foundation

@MainActor
public struct ImageStore {
    private static let cache = NSCache<NSString, NSImage>()
    public let folder: URL

    public init(folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        self.folder = folder
    }

    private func key(_ filename: String) -> NSString { url(of: filename).path as NSString }

    public func url(of filename: String) -> URL { folder.appendingPathComponent(filename) }

    public func image(named filename: String) -> NSImage? {
        guard !filename.isEmpty else { return nil }
        if let cached = Self.cache.object(forKey: key(filename)) { return cached }
        guard let image = NSImage(contentsOf: url(of: filename)) else { return nil }
        Self.cache.setObject(image, forKey: key(filename))
        return image
    }

    public func importImage(from source: URL, named name: String? = nil) throws -> String {
        let name = name ?? source.lastPathComponent
        let target = url(of: name)
        if source.standardizedFileURL != target.standardizedFileURL {
            if FileManager.default.fileExists(atPath: target.path) { try FileManager.default.removeItem(at: target) }
            try FileManager.default.copyItem(at: source, to: target)
        }
        Self.cache.removeObject(forKey: key(name))
        return name
    }

    public func importImage(from source: URL, position: Int, tag: String) throws -> String {
        let suffix = source.pathExtension.isEmpty ? "png" : source.pathExtension.lowercased()
        let name = "pos_\(position)_\(tag)_\(Int(Date().timeIntervalSince1970))_\(UUID().uuidString.prefix(4)).\(suffix)"
        return try importImage(from: source, named: name)
    }
}
