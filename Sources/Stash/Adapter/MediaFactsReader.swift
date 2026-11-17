import AVFoundation
import CoreGraphics
import Foundation
import ImageIO

public enum MediaFactsReader {
    public static let rotatedOrientations: Set<Int> = [5, 6, 7, 8]
    public static let chunk = 200
    public static let pause: Duration = .seconds(1)

    public static func stream(_ files: [MediaFile]) -> AsyncStream<[(stamp: String, facts: MediaFacts)]> {
        AsyncStream { continuation in
            let task = Task.detached(priority: .utility) {
                var done: [(stamp: String, facts: MediaFacts)] = []
                let clock = ContinuousClock()
                var last = clock.now
                for file in files {
                    if Task.isCancelled { break }
                    done.append((file.stamp, await read(file)))
                    if done.count >= chunk || clock.now - last > pause {
                        continuation.yield(done)
                        done = []
                        last = clock.now
                    }
                }
                if !done.isEmpty { continuation.yield(done) }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    public static func read(_ file: MediaFile) async -> MediaFacts {
        switch file.kind {
        case .image: image(file.url)
        case .pdf: pdf(file.url)
        case .video: await video(file.url)
        case .document, .other: MediaFacts()
        }
    }

    public static func image(_ url: URL) -> MediaFacts {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, options),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, options) as? [CFString: Any] else { return MediaFacts() }
        var width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue
        var height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue
        if let orientation = (properties[kCGImagePropertyOrientation] as? NSNumber)?.intValue, rotatedOrientations.contains(orientation) {
            swap(&width, &height)
        }
        let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
        let tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]
        let stamp = exif[kCGImagePropertyExifDateTimeOriginal] as? String ?? exif[kCGImagePropertyExifDateTimeDigitized] as? String
            ?? tiff[kCGImagePropertyTIFFDateTime] as? String
        let offset = exif[kCGImagePropertyExifOffsetTimeOriginal] as? String ?? exif[kCGImagePropertyExifOffsetTime] as? String
        let gps = properties[kCGImagePropertyGPSDictionary] as? [CFString: Any] ?? [:]
        return MediaFacts(width: width, height: height, captured: stamp.flatMap { capture($0, offset: offset) },
                          latitude: coordinate(gps[kCGImagePropertyGPSLatitude], ref: gps[kCGImagePropertyGPSLatitudeRef], negative: "S"),
                          longitude: coordinate(gps[kCGImagePropertyGPSLongitude], ref: gps[kCGImagePropertyGPSLongitudeRef], negative: "W"))
    }

    public static func pdf(_ url: URL) -> MediaFacts {
        guard let document = CGPDFDocument(url as CFURL) else { return MediaFacts() }
        return MediaFacts(pages: document.numberOfPages)
    }

    public static func video(_ url: URL) async -> MediaFacts {
        let asset = AVURLAsset(url: url)
        var facts = MediaFacts()
        if let duration = try? await asset.load(.duration), duration.isNumeric {
            facts.duration = duration.seconds
        }
        if let track = try? await asset.loadTracks(withMediaType: .video).first,
           let (size, transform) = try? await track.load(.naturalSize, .preferredTransform) {
            let shown = size.applying(transform)
            facts.width = Int(abs(shown.width).rounded())
            facts.height = Int(abs(shown.height).rounded())
        }
        return facts
    }

    public static func coordinate(_ value: Any?, ref: Any?, negative: String) -> Double? {
        guard let number = value as? NSNumber else { return nil }
        let sign = (ref as? String)?.uppercased() == negative ? -1.0 : 1.0
        return number.doubleValue * sign
    }

    public static func capture(_ text: String, offset: String?) -> Date? {
        let numbers = text.split(whereSeparator: { $0 == ":" || $0 == " " || $0 == "-" || $0 == "T" }).compactMap { Int($0) }
        guard numbers.count >= 6, numbers[0] > 0 else { return nil }
        var parts = DateComponents()
        parts.year = numbers[0]
        parts.month = numbers[1]
        parts.day = numbers[2]
        parts.hour = numbers[3]
        parts.minute = numbers[4]
        parts.second = numbers[5]
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = offset.flatMap(zone) ?? .current
        return calendar.date(from: parts)
    }

    public static func zone(_ offset: String) -> TimeZone? {
        let sign = offset.hasPrefix("-") ? -1 : 1
        let numbers = offset.dropFirst().split(separator: ":").compactMap { Int($0) }
        guard numbers.count == 2 else { return nil }
        return TimeZone(secondsFromGMT: sign * (numbers[0] * 3600 + numbers[1] * 60))
    }
}
