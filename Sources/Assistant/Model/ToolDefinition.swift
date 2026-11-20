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
