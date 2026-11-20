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

    public var phrases: [Phrase] {
        var parts = [link.map { Phrase("stash.origin.taken", $0) } ?? Phrase("stash.origin.from", source, field)]
        if let since { parts.append(Phrase("stash.origin.since", SyncStatus.clock(since))) }
        if locallyChanged { parts.append(Phrase("stash.origin.changed")) }
        return parts
    }
}
