import Foundation

public struct ToolRegistry: Sendable {
    let tools: [any ToolPort]
    let waiting: [WaitingTools]

    public init(tools: [any ToolPort], waiting: [WaitingTools] = []) {
        self.tools = tools
        self.waiting = waiting
    }

    static let renamedTools = ["create_plan": "create_steps", "update_plan": "update_steps", "read_stock_plan": "read_stock_needs",
                                "propose_stock_project": "save_stock_project_file"]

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
        var result = await tool.run(ToolInput(json: inputJSON), scope: scope)
        if tool.readsForeignText { result.foreignSource = name }
        return result
    }
}
