import Foundation

public struct Mention: Codable, Sendable, Equatable, Hashable, Identifiable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        case project
        case customer
        case contact
        case item
        case mail
        case file
        case dataset
        case note

        public var key: String {
            switch self {
            case .project: "assistant.mention.project"
            case .customer: "assistant.mention.customer"
            case .contact: "assistant.mention.contact"
            case .item: "assistant.mention.item"
            case .mail: "assistant.mention.mail"
            case .file: "assistant.mention.file"
            case .dataset: "assistant.mention.dataset"
            case .note: "assistant.mention.note"
            }
        }
    }

    public let kind: Kind
    public let key: String
    public let name: String
    public let detail: String

    public init(kind: Kind, key: String, name: String, detail: String = "") {
        self.kind = kind
        self.key = key
        self.name = name
        self.detail = detail
    }

    public var id: String { kind.rawValue + ":" + key }

    public static func merged(_ first: [Mention], _ second: [Mention]) -> [Mention] {
        var seen = Set<String>()
        return (first + second).filter { seen.insert($0.id).inserted }
    }
}
