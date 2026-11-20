import Compression
import Core
import Foundation

public enum ZipImport {
    public static let allowed: Set<String> = ["csv", "txt", "json", "png", "jpg", "jpeg", "heic"]

    public struct Expanded {
        public let urls: [URL]
        public let folder: URL?
        public let skipped: Int

        public func cleanup() {
            if let folder { try? FileManager.default.removeItem(at: folder) }
        }
    }

    public static func expand(_ urls: [URL], in base: URL = FileManager.default.temporaryDirectory) throws -> Expanded {
        guard urls.contains(where: { $0.pathExtension.lowercased() == "zip" }) else { return Expanded(urls: urls, folder: nil, skipped: 0) }
        let folder = base.appendingPathComponent("stash-zip-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var result: [URL] = []
        var seen = Set<String>()
        var skipped = 0
        do {
            for url in urls {
                guard url.pathExtension.lowercased() == "zip" else { result.append(url); continue }
                let archive = try ZipArchive(url: url)
                for entry in archive.entries where !entry.isDirectory {
                    guard let name = ZipArchive.safeName(entry.name),
                          allowed.contains((name as NSString).pathExtension.lowercased()), seen.insert(name).inserted else {
                        skipped += 1
                        continue
                    }
                    let target = folder.appendingPathComponent(name)
                    try archive.contents(of: entry).write(to: target)
                    result.append(target)
                }
            }
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
        return Expanded(urls: result, folder: folder, skipped: skipped)
    }
}
