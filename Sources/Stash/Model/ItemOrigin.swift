import Foundation

struct ItemOrigin: Codable, Equatable, Sendable {
    var src: String
    var rec: String?
    var at: String
    var values: [String: String]
    var since: [String: String]
    var kept: [String]?
    var gone: String?

    var keptColumns: Set<String> { Set(kept ?? []) }
}

struct OriginStamp: Equatable, Sendable {
    let src: String
    let at: Date

    static func file(_ name: String, at: Date = Date()) -> OriginStamp { OriginStamp(src: "datei/" + name, at: at) }
}

struct ValueOrigin: Equatable, Sendable {
    let source: String
    let field: String
    let since: Date?
    let locallyChanged: Bool

    var text: String {
        var parts = ["Aus \(source) \u{203A} Feld \u{201E}\(field)\u{201C}"]
        if let since { parts.append("seit " + SyncStatus.clock(since)) }
        if locallyChanged { parts.append("lokal geändert") }
        return parts.joined(separator: " \u{00B7} ")
    }
}
