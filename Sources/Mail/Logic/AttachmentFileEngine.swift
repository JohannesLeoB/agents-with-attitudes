import Core
import CoreGraphics
import Design
import Foundation

enum AttachmentFileEngine {
    static let digestBytes = 8
    static let fallbackName = "attachment"

    static func total(_ files: [StoredAttachment]) -> Int {
        files.reduce(0) { $0 + $1.size }
    }

    static func oldestFirst(_ files: [StoredAttachment]) -> [StoredAttachment] {
        files.sorted { left, right in
            if left.age != right.age { return left.age < right.age }
            if left.storedAt != right.storedAt { return left.storedAt < right.storedAt }
            return left.identity < right.identity
        }
    }

    static func evictions(_ files: [StoredAttachment], limit: Int?) -> [StoredAttachment] {
        guard let limit else { return [] }
        var remaining = total(files)
        var gone: [StoredAttachment] = []
        for file in oldestFirst(files) where remaining > limit {
            gone.append(file)
            remaining -= file.size
        }
        return gone
    }

    static func admits(_ incoming: StoredAttachment, among files: [StoredAttachment], limit: Int?) -> Bool {
        let others = files.filter { $0.identity != incoming.identity }
        return !evictions(others + [incoming], limit: limit).contains { $0.identity == incoming.identity }
    }

    static func relativePath(connector: String, message: String, attachment: String, filename: String) -> String {
        [digest(connector), digest(message), digest(attachment), safeName(filename)].joined(separator: "/")
    }

    static func connectorDirectory(_ connector: String) -> String {
        digest(connector)
    }

    static func digest(_ text: String) -> String {
        String(Fingerprint.hex(Data(text.utf8)).prefix(digestBytes * 2))
    }

    static func safeName(_ name: String) -> String {
        FileName.safe(name, fallback: fallbackName)
    }
}
