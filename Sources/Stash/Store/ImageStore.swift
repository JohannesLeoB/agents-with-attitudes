import Foundation
import AppKit

@MainActor
enum ImageStore {
    private static let cache = NSCache<NSString, NSImage>()

    static func image(named filename: String) -> NSImage? {
        guard !filename.isEmpty else { return nil }
        if let cached = cache.object(forKey: filename as NSString) { return cached }
        let url = AppPaths.imagesDir.appendingPathComponent(filename)
        guard let image = NSImage(contentsOf: url) else { return nil }
        cache.setObject(image, forKey: filename as NSString)
        return image
    }

    static func invalidate(_ filename: String) { cache.removeObject(forKey: filename as NSString) }

    @discardableResult
    static func photoName(position: Int, pathExtension: String) -> String {
        let ext = pathExtension.lowercased()
        let safe = ["png", "jpg", "jpeg", "heic", "tiff"].contains(ext) ? ext : "jpg"
        return String(format: "pos_%03d_foto.%@", position, safe)
    }

    static func importImage(from url: URL, preferredName: String? = nil) throws -> String {
        let name = preferredName ?? url.lastPathComponent
        let target = AppPaths.imagesDir.appendingPathComponent(name)
        if url.standardizedFileURL != target.standardizedFileURL {
            if FileManager.default.fileExists(atPath: target.path) { try FileManager.default.removeItem(at: target) }
            try FileManager.default.copyItem(at: url, to: target)
        }
        invalidate(name)
        return name
    }

    static func symbolName(_ requested: String, category: String) -> String {
        if !requested.isEmpty, NSImage(systemSymbolName: requested, accessibilityDescription: nil) != nil {
            return requested
        }
        return MainCategory.symbol(for: category)
    }
}
