import Foundation

public enum MaterialPart: String, Codable, CaseIterable, Identifiable, Sendable {
    case front
    case cabinet = "carcass"
    case plinth
    case drawers
    case handle
    case worktop

    public var id: String { rawValue }

    public var key: String { "draws.part." + rawValue }
}

public struct MaterialOption: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let note: String

    public init(id: String, name: String, note: String = "") {
        self.id = id
        self.name = name
        self.note = note
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        name = try values.decodeIfPresent(String.self, forKey: .name) ?? ""
        id = try values.decodeIfPresent(String.self, forKey: .id) ?? name
        note = try values.decodeIfPresent(String.self, forKey: .note) ?? ""
    }
}
