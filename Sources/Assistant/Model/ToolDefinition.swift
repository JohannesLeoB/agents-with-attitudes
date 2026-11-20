import Estimate
import Foundation
import Hub

struct ToolDefinition: Encodable, Equatable, Sendable {
    struct Property: Encodable, Equatable, Sendable {
        let type: String
        let description: String
    }

    struct InputSchema: Encodable, Equatable, Sendable {
        let type = "object"
        let properties: [String: Property]
        let required: [String]
    }

    struct Citations: Encodable, Equatable, Sendable {
        let enabled: Bool
    }

    static let webSearchName = "web_search"
    static let webFetchName = "web_fetch"
    static let toolSearch = ToolDefinition(server: "tool_search_tool_bm25_20251119", name: "tool_search_tool_bm25")
    static let web = [
        ToolDefinition(server: "web_search_20260209", name: webSearchName),
        ToolDefinition(server: "web_fetch_20260209", name: webFetchName, citations: Citations(enabled: true)),
    ]

    let type: String?
    let name: String
    let description: String?
    let inputSchema: InputSchema?
    let citations: Citations?
    var deferLoading: Bool?
    var cacheControl: CacheControl?

    init(server type: String, name: String, citations: Citations? = nil) {
        self.type = type
        self.name = name
        self.description = nil
        self.inputSchema = nil
        self.citations = citations
    }

    init(tool: any ToolPort, text: any TextPort) {
        var properties: [String: Property] = [:]
        var required: [String] = []
        for parameter in tool.parameters {
            properties[parameter.name] = Property(
                type: parameter.kind.rawValue,
                description: text.text(tool.parameterKey(parameter.name), []))
            if parameter.required { required.append(parameter.name) }
        }
        self.type = nil
        self.name = tool.name
        self.description = text.text(tool.descriptionKey, [])
        self.inputSchema = InputSchema(properties: properties, required: required)
        self.citations = nil
        self.deferLoading = tool.kit == .workbench ? nil : true
    }

    enum CodingKeys: String, CodingKey {
        case type, name, description, inputSchema = "input_schema", citations, deferLoading = "defer_loading"
        case cacheControl = "cache_control"
    }
}

struct CacheControl: Encodable, Equatable, Sendable {
    let type = "ephemeral"

    init() {}
}

public struct ToolInput: Sendable, Equatable {
    let values: [String: String]

    init(_ values: [String: String] = [:]) {
        self.values = values
    }

    init(json: Data) {
        let object = (try? JSONDecoder().decode([String: JSONValue].self, from: json)) ?? [:]
        self.values = object.compactMapValues(\.scalarText)
    }

    func text(_ key: String) -> String {
        (values[key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func optionalText(_ key: String) -> String? {
        let value = text(key)
        return value.isEmpty ? nil : value
    }

    func integer(_ key: String) -> Int? {
        Int(text(key))
    }

    func number(_ key: String) -> Double? {
        Double(text(key))
    }

    func flag(_ key: String) -> Bool {
        text(key).lowercased() == "true"
    }
}

struct ToolManifest: Sendable, Equatable {
    static let version = 2
    static let umbrellaID = "ASSISTANT_TOOL_CALL"

    private let identifiers: [String: String]

    init(tools: [any ToolPort]) {
        var identifiers: [String: String] = [:]
        for tool in tools { identifiers[tool.name] = tool.manifestID }
        self.identifiers = identifiers
    }

    func identifier(forTool name: String) -> String {
        identifiers[name] ?? Self.umbrellaID
    }
}

public struct ToolParameter: Sendable, Equatable {
    public enum Kind: String, Sendable, Equatable {
        case string
        case integer
        case number
    }

    let name: String
    let kind: Kind
    let required: Bool

    init(_ name: String, kind: Kind = .string, required: Bool = false) {
        self.name = name
        self.kind = kind
        self.required = required
    }
}

public struct ToolResult: Sendable, Equatable {
    var lines: [Phrase]
    var isError: Bool
    var cards: [ContentBlock]

    init(lines: [Phrase], isError: Bool = false, cards: [ContentBlock] = []) {
        self.lines = lines
        self.isError = isError
        self.cards = cards
    }

    init(_ line: Phrase, isError: Bool = false, cards: [ContentBlock] = []) {
        self.init(lines: [line], isError: isError, cards: cards)
    }

    static func failure(_ key: String, _ arguments: String...) -> ToolResult {
        ToolResult(.key(key, arguments), isError: true)
    }

    func render(_ text: any TextPort) -> String {
        lines.map { $0.render(text) }.joined(separator: "\n")
    }
}

public struct ToolScope: Sendable, Equatable {
    var projectID: String?
    var driveFolderID: String?
    var taskListID: String?
    var conversation: UUID?
    var earth: Bool

    init(projectID: String? = nil, driveFolderID: String? = nil, taskListID: String? = nil, conversation: UUID? = nil, earth: Bool = false) {
        self.projectID = Self.clean(projectID)
        self.driveFolderID = Self.clean(driveFolderID)
        self.taskListID = Self.clean(taskListID)
        self.conversation = conversation
        self.earth = earth
    }

    private static func clean(_ value: String?) -> String? {
        let trimmed = (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

public enum ToolKit: String, CaseIterable, Sendable, Equatable {
    case notes
    case mail
    case calendar
    case contacts
    case files
    case projects
    case time
    case estimate
    case stock
    case draws
    case workbench
}

public enum ToolAccess: String, Sendable, Equatable {
    case read
    case propose
    case write
}

indirect enum Phrase: Codable, Sendable, Equatable {
    case key(String, [String])
    case raw(String)
    case notice(Notice)
    case join([Phrase], String)

    static func make(_ key: String, _ arguments: String...) -> Phrase {
        .key(key, arguments)
    }

    func render(_ text: any TextPort) -> String {
        switch self {
        case .key(let key, let arguments): text.text(key, arguments)
        case .raw(let value): value
        case .notice(let notice): Self.render(notice, text)
        case .join(let parts, let separator): parts.map { $0.render(text) }.joined(separator: separator)
        }
    }

    private static func render(_ notice: Notice, _ text: any TextPort) -> String {
        let words = notice.arguments.map { $0.hasPrefix("estimate.") ? text.text($0, []) : $0 }
        return text.text(notice.key, notice.key == Notice.openFieldsHint ? [words.joined(separator: ", ")] : words)
    }
}

public enum PrivacyCategory: String, CaseIterable, Codable, Sendable, Equatable {
    case mail
    case calendar
    case contacts
    case drive
    case clickUp
    case notes
    case todos = "tasks"
    case catalogEstimate
    case projects = "studioKnowledge"
    case chat
    case time
    case earth

    public var key: String {
        switch self {
        case .mail: "settings.privacy.category.mail"
        case .calendar: "settings.privacy.category.calendar"
        case .contacts: "settings.privacy.category.contacts"
        case .drive: "settings.privacy.category.drive"
        case .clickUp: "settings.privacy.category.clickUp"
        case .notes: "settings.privacy.category.notes"
        case .todos: "settings.privacy.category.todos"
        case .catalogEstimate: "settings.privacy.category.catalogEstimate"
        case .projects: "settings.privacy.category.projects"
        case .chat: "settings.privacy.category.chat"
        case .time: "settings.privacy.category.time"
        case .earth: "settings.privacy.category.earth"
        }
    }
}

public struct PrivacySettings: Codable, Equatable, Sendable {
    public var disabled: Set<PrivacyCategory>

    init(disabled: Set<PrivacyCategory> = []) {
        self.disabled = disabled
    }

    static let closed = PrivacySettings(disabled: Set(PrivacyCategory.allCases))

    public func shares(_ category: PrivacyCategory) -> Bool {
        disabled.contains(category) == false
    }
}

struct PrivacySnapshot: Sendable, Equatable {
    var choices: PrivacyChoices
    var settings: PrivacySettings

    init(choices: PrivacyChoices = PrivacyChoices(), settings: PrivacySettings = PrivacySettings()) {
        self.choices = choices
        self.settings = settings
    }

    var assistantOff: Bool { choices.assistantOff }
    var chatFiles: Bool { choices.chatFiles }

    func shares(_ category: PrivacyCategory) -> Bool {
        settings.shares(category)
    }
}
