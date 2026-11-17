import Foundation

public struct ProjectDraft: Equatable, Sendable {
    public var start: ProjectStart
    public var customer: String
    public var title: String
    public var code: String
    public var year: Int
    public var supplementTo: String

    public init(start: ProjectStart = .project, customer: String, title: String = "", code: String, year: Int, supplementTo: String = "") {
        self.start = start
        self.customer = customer
        self.title = title
        self.code = code
        self.year = year
        self.supplementTo = supplementTo
    }

    public var facts: ProjectFacts {
        ProjectFacts(title: title, customer: customer, code: code, lead: start == .lead, supplementTo: start == .supplement ? supplementTo : "")
    }
}

public struct ProjectProposal: Equatable, Sendable {
    public let id: String?
    public let name: String
    public let folders: [String]

    public init(id: String?, name: String, folders: [String]) {
        self.id = id
        self.name = name
        self.folders = folders
    }
}
