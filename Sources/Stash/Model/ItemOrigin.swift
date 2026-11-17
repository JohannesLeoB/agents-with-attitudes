import Foundation

public struct ItemOrigin: Codable, Equatable, Sendable {
    public var src: String
    public var rec: String?
    public var at: String
    public var values: [String: String]
    public var since: [String: String]
    public var kept: [String]?
    public var gone: String?
    public var taken: [String: TakenValue]?

    public var keptColumns: Set<String> { Set(kept ?? []) }
}

public struct TakenValue: Codable, Equatable, Sendable {
    public var url: String
    public var at: String
    public var value: String
}

public struct TakenOrigin: Codable, Equatable, Sendable {
    public var taken: [String: TakenValue]?
}

public struct OriginStamp: Equatable, Sendable {
    public let src: String
    public let at: Date

    public static func file(_ name: String, at: Date = Date()) -> OriginStamp { OriginStamp(src: "datei/" + name, at: at) }
}

public struct ValueOrigin: Equatable, Sendable {
    public let source: String
    public let field: String
    public let since: Date?
    public let locallyChanged: Bool
    public var link: String?

    public var text: String {
        var parts = [link.map { "Übernommen von \($0)" } ?? "Aus \(source) \u{203A} Feld \u{201E}\(field)\u{201C}"]
        if let since { parts.append("seit " + SyncStatus.clock(since)) }
        if locallyChanged { parts.append("lokal geändert") }
        return parts.joined(separator: " \u{00B7} ")
    }
}
