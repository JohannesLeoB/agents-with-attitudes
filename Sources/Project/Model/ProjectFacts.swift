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

    public init(title: String = "", customer: String = "", code: String = "", phase: String = "", kind: String = "",
                favorite: Bool = false, lead: Bool = false, archived: Bool = false, supplementTo: String = "",
                fields: [String: String] = [:], note: String = "", cart: [CartItem] = []) {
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
        cart = (try? values.decodeIfPresent([CartItem].self, forKey: .cart)) ?? []
        var fields: [String: String] = [:]
        if let nested = try? values.nestedContainer(keyedBy: FieldKey.self, forKey: .fields) {
            for key in nested.allKeys {
                if let text = try? nested.decode(String.self, forKey: key) { fields[key.stringValue] = text }
            }
        }
        self.fields = fields
    }

    public static let empty = ProjectFacts()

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
