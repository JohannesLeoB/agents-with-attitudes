import Foundation

public struct StockChange: Codable, Sendable, Equatable, Identifiable {
    public static let archived = "archived"

    public enum Kind: String, Codable, Sendable, CaseIterable {
        case book
        case setStock = "set_stock"
        case basket
        case project
        case create
        case update
        case status
        case delete

        static let stored: [String: Kind] = [
            "buchen": .book, "bestand_setzen": .setStock, "korb": .basket, "projekt": .project,
            "anlegen": .create, "aendern": .update, "loeschen": .delete,
        ]

        public init(from decoder: any Decoder) throws {
            let value = try decoder.singleValueContainer().decode(String.self)
            guard let kind = Kind(rawValue: value) ?? Self.stored[value] else {
                throw DecodingError.dataCorrupted(DecodingError.Context(codingPath: decoder.codingPath, debugDescription: value))
            }
            self = kind
        }
    }

    public typealias State = ProposalState

    public static let reasons = ["incoming", "outgoing", "correction", "project"]

    public var id: UUID
    public var kind: Kind
    public var position: Int?
    public var amount: Int?
    public var target: String
    public var fields: [String: String]
    public var title: String
    public var state: State
    public var outcome: String?
    public var place: String?
    public var source: String?
    public var reason: String?

    public init(id: UUID = UUID(), kind: Kind, position: Int?, amount: Int?, target: String, fields: [String: String],
                title: String, state: State = .pending, outcome: String? = nil, place: String? = nil, source: String? = nil,
                reason: String? = nil) {
        self.id = id
        self.kind = kind
        self.position = position
        self.amount = amount
        self.target = target
        self.fields = fields
        self.title = title
        self.state = state
        self.outcome = outcome
        self.place = place
        self.source = source
        self.reason = reason
    }

    public var sourceHost: String? { source.map(WebSource.host) }

    public func fits(_ current: String) -> Bool { place == current }
}
