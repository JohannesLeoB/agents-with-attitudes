import Foundation

public enum Cell: Equatable, Sendable, Decodable {
    case text(String)
    case number(Decimal)
    case flag(Bool)
    case list([Cell])
    case files([AttachmentRef])
    case person(name: String, email: String)
    case unreadable(String)
    case empty

    public init(from decoder: any Decoder) throws {
        let value = try JSONValue(from: decoder)
        switch value {
        case .array(let items):
            if items.isEmpty { self = .empty; return }
            if let files = try? [AttachmentRef](from: decoder) { self = .files(files); return }
            self = .list(items.map(Self.cell))
        default:
            self = Self.cell(value)
        }
    }

    private static func cell(_ value: JSONValue) -> Cell {
        switch value {
        case .null: .empty
        case .string(let text): .text(text)
        case .number(let number): .number(number)
        case .bool(let flag): .flag(flag)
        case .array(let items): .list(items.map(cell))
        case .object(let fields): object(fields, raw: value)
        }
    }

    private static func object(_ fields: [String: JSONValue], raw: JSONValue) -> Cell {
        if case .string(let email)? = fields["email"] {
            if case .string(let name)? = fields["name"] { return .person(name: name, email: email) }
            return .person(name: "", email: email)
        }
        if case .string(let text)? = fields["text"], fields.keys.allSatisfy({ $0 == "text" || $0 == "type" }), symbology(fields["type"]) {
            return .text(text)
        }
        return .unreadable(raw.text)
    }

    private static func symbology(_ value: JSONValue?) -> Bool {
        switch value {
        case nil, .null?, .string?: true
        default: false
        }
    }
}
