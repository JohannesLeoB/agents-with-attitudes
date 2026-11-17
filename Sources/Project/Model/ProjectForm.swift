import Foundation

public struct ProjectForm: Codable, Equatable, Sendable {
    public var phases: [String]
    public var kinds: [String]
    public var starts: [ProjectStart]
    public var order: ProjectOrder
    public var sections: [ProjectFormSection]

    public init(phases: [String], kinds: [String], starts: [ProjectStart], order: ProjectOrder, sections: [ProjectFormSection]) {
        self.phases = phases
        self.kinds = kinds
        self.starts = starts
        self.order = order
        self.sections = sections
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        phases = try values.decodeIfPresent([String].self, forKey: .phases) ?? []
        kinds = try values.decodeIfPresent([String].self, forKey: .kinds) ?? []
        starts = try values.decodeIfPresent([ProjectStart].self, forKey: .starts) ?? ProjectStart.allCases
        order = try values.decodeIfPresent(ProjectOrder.self, forKey: .order) ?? ProjectOrder()
        sections = try values.decodeIfPresent([ProjectFormSection].self, forKey: .sections) ?? []
    }

    public static let empty = ProjectForm(phases: [], kinds: [], starts: ProjectStart.allCases, order: ProjectOrder(), sections: [])
}

public struct ProjectFormSection: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var name: String?
    public var fields: [ProjectFormField]

    public init(id: String, name: String? = nil, fields: [ProjectFormField]) {
        self.id = id
        self.name = name
        self.fields = fields
    }

    public var key: String { "projects.section." + id }
}

public struct ProjectFormField: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var name: String?
    public var on: Bool

    public init(id: String, name: String? = nil, on: Bool = true) {
        self.id = id
        self.name = name
        self.on = on
    }

    public var key: String { "projects.field." + id }

    public var builtin: ProjectFieldKey? { name == nil ? ProjectFieldKey(rawValue: id) : nil }
}

public enum ProjectFieldKey: String, CaseIterable, Sendable {
    case number
    case customer
    case title
    case supplementTo
    case folders
}

public enum ProjectStart: String, CaseIterable, Codable, Sendable, Identifiable {
    case project
    case lead
    case supplement

    public var id: String { rawValue }

    public var key: String { "projects.start." + rawValue }
}

public struct ProjectOrder: Codable, Equatable, Sendable {
    public var sort: ProjectSort
    public var group: ProjectGrouping

    public init(sort: ProjectSort = .number, group: ProjectGrouping = .none) {
        self.sort = sort
        self.group = group
    }
}

public enum ProjectSort: String, CaseIterable, Codable, Sendable {
    case number
    case name
    case date
    case kind

    public var key: String { "projects.sort." + rawValue }
}

public enum ProjectGrouping: String, CaseIterable, Codable, Sendable {
    case none
    case kind
    case phase
    case customer

    public var key: String { "projects.group." + rawValue }
}

public enum ProjectCategory: String, CaseIterable, Sendable, Identifiable {
    case active
    case favorites
    case leads
    case incomplete
    case archived

    public var id: String { rawValue }

    public var key: String { "projects.category." + rawValue }
}
