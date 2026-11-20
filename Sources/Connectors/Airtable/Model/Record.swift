import Foundation

public struct Record: Equatable, Sendable {
    public let id: String
    public let fields: [String: FieldValue]

    public init(id: String, fields: [String: FieldValue]) {
        self.id = id
        self.fields = fields
    }
}
