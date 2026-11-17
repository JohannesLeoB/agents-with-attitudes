import Foundation

public struct ProjectDraft: Equatable, Sendable {
    public var customer: String
    public var code: String
    public var year: Int

    public init(customer: String, code: String, year: Int) {
        self.customer = customer
        self.code = code
        self.year = year
    }
}

public struct ProjectProposal: Equatable, Sendable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}
