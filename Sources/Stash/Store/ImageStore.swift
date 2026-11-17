import Foundation
import AppKit

@MainActor
public enum ImageStore {
    private static let cache = NSCache<NSString, NSImage>()
    public static var folder: URL = AppPaths.imagesDir

    public static func use(_ dataset: StashDataset, root: URL) {
        let url = StashSpace.folders(for: dataset, in: root).images
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        folder = url
    }

    private static func key(_ filename: String, in base: URL) -> NSString { (base.path + "/" + filename) as NSString }

    public static func image(named filename: String) -> NSImage? {
        guard !filename.isEmpty else { return nil }
        if let cached = cache.object(forKey: key(filename, in: folder)) { return cached }
        let url = folder.appendingPathComponent(filename)
        guard let image = NSImage(contentsOf: url) else { return nil }
        cache.setObject(image, forKey: key(filename, in: folder))
        return image
    }

    public static func invalidate(_ filename: String) { cache.removeObject(forKey: key(filename, in: folder)) }

    @discardableResult
    public static func photoName(position: Int, pathExtension: String) -> String {
        let ext = pathExtension.lowercased()
        let safe = ["png", "jpg", "jpeg", "heic", "tiff"].contains(ext) ? ext : "jpg"
        return String(format: "pos_%03d_foto.%@", position, safe)
    }

    public static func uniqueName(position: Int, tag: String, from url: URL) -> String {
        let ext = url.pathExtension.isEmpty ? "png" : url.pathExtension.lowercased()
        return "pos_\(position)_\(tag)_\(Int(Date().timeIntervalSince1970))_\(Int.random(in: 100...999)).\(ext)"
    }

    public static func importImage(from url: URL, preferredName: String? = nil, into chosen: URL? = nil) throws -> String {
        let name = preferredName ?? url.lastPathComponent
        let base = chosen ?? folder
        if chosen != nil { try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true) }
        let target = base.appendingPathComponent(name)
        if url.standardizedFileURL != target.standardizedFileURL {
            if FileManager.default.fileExists(atPath: target.path) { try FileManager.default.removeItem(at: target) }
            try FileManager.default.copyItem(at: url, to: target)
        }
        cache.removeObject(forKey: key(name, in: base))
        return name
    }

    public static func symbolName(_ requested: String, category: String) -> String {
        if !requested.isEmpty, NSImage(systemSymbolName: requested, accessibilityDescription: nil) != nil {
            return requested
        }
        return MainCategory.symbol(for: category)
    }
}
