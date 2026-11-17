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
    public var facts: ProjectFacts
    public let factsStatus: ProjectFactsStatus

    public init(id: String, year: Int?, serial: Int?, customer: String, code: String, name: String, modified: Date?,
                connectors: [String], facts: ProjectFacts = .empty, factsStatus: ProjectFactsStatus = .loaded) {
        self.id = id
        self.year = year
        self.serial = serial
        self.customer = customer
        self.code = code
        self.name = name
        self.modified = modified
        self.connectors = connectors
        self.facts = facts
        self.factsStatus = factsStatus
    }

    public var factsLoaded: Bool { factsStatus == .loaded }

    public var numbered: Bool { year != nil && serial != nil }

    public var lead: Bool { facts.lead }

    public var title: String {
        let title = facts.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !title.isEmpty { return title }
        return customer.isEmpty ? name : customer
    }

    public var number: String { numbered && !lead ? id : "" }

    public func identified(by id: String) -> Project {
        Project(id: id, year: year, serial: serial, customer: customer, code: code, name: name, modified: modified, connectors: connectors,
                facts: facts, factsStatus: factsStatus)
    }
}
