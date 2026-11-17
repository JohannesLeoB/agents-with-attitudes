import AppKit
import QuickLookThumbnailing

@MainActor
public final class ThumbnailStore {
    public static let shared = ThumbnailStore()

    private let cache = NSCache<NSString, NSImage>()

    public func cached(_ file: MediaFile, side: Double) -> NSImage? {
        cache.object(forKey: key(file, side: side) as NSString)
    }

    public func image(_ file: MediaFile, side: Double, scale: Double) async -> NSImage? {
        let key = key(file, side: side) as NSString
        if let hit = cache.object(forKey: key) { return hit }
        let types: QLThumbnailGenerator.Request.RepresentationTypes = file.cloud ? .icon : .all
        let request = QLThumbnailGenerator.Request(fileAt: file.url, size: CGSize(width: side, height: side), scale: CGFloat(scale),
                                                   representationTypes: types)
        let generator = QLThumbnailGenerator.shared
        let picture: CGImage? = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                generator.generateBestRepresentation(for: request) { representation, _ in
                    continuation.resume(returning: representation?.cgImage)
                }
            }
        } onCancel: {
            generator.cancel(request)
        }
        guard let picture else { return nil }
        let image = NSImage(cgImage: picture, size: NSSize(width: Double(picture.width) / scale, height: Double(picture.height) / scale))
        cache.setObject(image, forKey: key)
        return image
    }

    private func key(_ file: MediaFile, side: Double) -> String {
        file.stamp + "|" + String(Int(side))
    }
}
