import Foundation

public struct ProjectFacts: Codable, Hashable, Sendable {
    public var title: String
    public var customer: String
    public var code: String
    public var phase: String
    public var kind: String
    public var favorite: Bool
    public var lead: Bool
    public var archived: Bool
    public var supplementTo: String
    public var fields: [String: String]
    public var note: String
    public var cart: [CartItem]
    public var links: [ProjectLink]

    public init(title: String = "", customer: String = "", code: String = "", phase: String = "", kind: String = "",
                favorite: Bool = false, lead: Bool = false, archived: Bool = false, supplementTo: String = "",
                fields: [String: String] = [:], note: String = "", cart: [CartItem] = [], links: [ProjectLink] = []) {
        self.title = title
        self.customer = customer
        self.code = code
        self.phase = phase
        self.kind = kind
        self.favorite = favorite
        self.lead = lead
        self.archived = archived
        self.supplementTo = supplementTo
        self.fields = fields
        self.note = note
        self.cart = cart
        self.links = links
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        title = (try? values.decodeIfPresent(String.self, forKey: .title)) ?? ""
        customer = (try? values.decodeIfPresent(String.self, forKey: .customer)) ?? ""
        code = (try? values.decodeIfPresent(String.self, forKey: .code)) ?? ""
        phase = (try? values.decodeIfPresent(String.self, forKey: .phase)) ?? ""
        kind = (try? values.decodeIfPresent(String.self, forKey: .kind)) ?? ""
        favorite = (try? values.decodeIfPresent(Bool.self, forKey: .favorite)) ?? false
        lead = (try? values.decodeIfPresent(Bool.self, forKey: .lead)) ?? false
        archived = (try? values.decodeIfPresent(Bool.self, forKey: .archived)) ?? false
        supplementTo = (try? values.decodeIfPresent(String.self, forKey: .supplementTo)) ?? ""
        note = (try? values.decodeIfPresent(String.self, forKey: .note)) ?? ""
        cart = values.readable(CartItem.self, forKey: .cart)
        links = values.readable(ProjectLink.self, forKey: .links)
        var fields: [String: String] = [:]
        if let nested = try? values.nestedContainer(keyedBy: FieldKey.self, forKey: .fields) {
            for key in nested.allKeys {
                if let text = try? nested.decode(String.self, forKey: key) { fields[key.stringValue] = text }
            }
        }
        self.fields = fields
    }

    public static let empty = ProjectFacts()

    public func link(_ kind: String) -> ProjectLink? {
        links.first { $0.kind == kind }
    }

    private struct FieldKey: CodingKey {
        let stringValue: String
        let intValue: Int? = nil

        init(stringValue: String) {
            self.stringValue = stringValue
        }

        init?(intValue: Int) {
            nil
        }
    }
}

extension KeyedDecodingContainer {
    func readable<T: Decodable>(_ type: T.Type, forKey key: Key) -> [T] {
        guard var list = try? nestedUnkeyedContainer(forKey: key) else { return [] }
        var found: [T] = []
        while !list.isAtEnd {
            if let value = try? list.decode(T.self) {
                found.append(value)
            } else if (try? list.decode(Unread.self)) == nil {
                break
            }
        }
        return found
    }
}

private struct Unread: Decodable {
    init(from decoder: any Decoder) throws {}
}
