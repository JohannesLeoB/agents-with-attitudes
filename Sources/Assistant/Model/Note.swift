import Foundation

public struct Note: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public internal(set) var body: String
    public var projectID: String?
    var color: String?
    let createdAt: Date
    public internal(set) var updatedAt: Date

    init(id: String = UUID().uuidString, body: String, projectID: String? = nil, color: String? = nil,
                createdAt: Date = Date(), updatedAt: Date = Date()) {
        self.id = id
        self.body = body
        self.projectID = projectID
        self.color = color
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var ref: String { String(id.prefix(6)) }
}
