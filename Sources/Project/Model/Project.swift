import Foundation

public struct Project: Identifiable, Hashable, Sendable {
    public let id: String
    public let year: Int?
    public let serial: Int?
    public let customer: String
    public let code: String
    public let name: String
    public let modified: Date?
    public var connectors: [String]

    public init(id: String, year: Int?, serial: Int?, customer: String, code: String, name: String, modified: Date?,
                connectors: [String]) {
        self.id = id
        self.year = year
        self.serial = serial
        self.customer = customer
        self.code = code
        self.name = name
        self.modified = modified
        self.connectors = connectors
    }

    public func identified(by id: String) -> Project {
        Project(id: id, year: year, serial: serial, customer: customer, code: code, name: name, modified: modified, connectors: connectors)
    }
}
