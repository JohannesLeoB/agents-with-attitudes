import Foundation

public struct AirtableSpace: Equatable, Sendable, Decodable {
    public let id: String
    public let name: String
    public let permission: String

    public init(id: String, name: String, permission: String) {
        self.id = id
        self.name = name
        self.permission = permission
    }

    private enum CodingKeys: String, CodingKey {
        case id, name
        case permission = "permissionLevel"
    }
}
