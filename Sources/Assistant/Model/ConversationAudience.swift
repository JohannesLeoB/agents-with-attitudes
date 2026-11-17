import Foundation

public struct ConversationAudience: Codable, Sendable, Equatable, Hashable, Identifiable {
    public enum Kind: String, Codable, Sendable {
        case general
        case project
        case dataset
    }

    public let kind: Kind
    public let key: String
    public let name: String

    public init(kind: Kind, key: String, name: String) {
        self.kind = kind
        self.key = key
        self.name = name
    }

    public static let general = ConversationAudience(kind: .general, key: "", name: "")

    public var id: String { kind.rawValue + ":" + key }

    public var projectNumber: String? { kind == .project ? key : nil }
}
