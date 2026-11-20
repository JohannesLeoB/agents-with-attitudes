import Foundation

public struct TableRecord: Equatable, Sendable {
    public let id: String
    public let created: Date?
    public let cells: [String: Cell]

    public init(id: String, created: Date? = nil, cells: [String: Cell]) {
        self.id = id
        self.created = created
        self.cells = cells
    }
}
