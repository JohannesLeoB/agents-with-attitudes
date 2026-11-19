import Foundation

public struct WaitingTools: Sendable, Equatable {
    public let connector: String
    public let tools: [String]

    public init(connector: String, tools: [String]) {
        self.connector = connector
        self.tools = tools
    }
}

public struct ToolRegistry: Sendable {
    let tools: [any ToolPort]
    let waiting: [WaitingTools]

    public init(tools: [any ToolPort], waiting: [WaitingTools] = []) {
        self.tools = tools
        self.waiting = waiting
    }

    static let renamedTools = ["create_plan": "create_steps", "update_plan": "update_steps", "read_stock_plan": "read_stock_needs"]

    static func currentName(_ stored: String) -> String {
        renamedTools[stored] ?? stored
    }

    var categories: Set<PrivacyCategory> { Set(tools.map(\.privacy)) }

    var manifest: ToolManifest { ToolManifest(tools: tools) }

    func tool(named name: String) -> (any ToolPort)? {
        tools.first { $0.name == name }
    }

    func run(name: String, inputJSON: Data, scope: ToolScope, allowed: Set<String>) async -> ToolResult {
        guard allowed.contains(name), let tool = tool(named: name) else {
            return .failure("assistant.engine.toolNotAllowed", name)
        }
        return await tool.run(ToolInput(json: inputJSON), scope: scope)
    }
}
