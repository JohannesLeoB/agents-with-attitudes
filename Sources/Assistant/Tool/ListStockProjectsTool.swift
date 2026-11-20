import Foundation

public struct ListStockProjectsTool: ToolPort {
    private let stock: any StockNeedsPort

    public init(stock: any StockNeedsPort) {
        self.stock = stock
    }

    public static let toolName = "list_stock_projects"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .catalogEstimate }
    public var kit: ToolKit { .stock }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var activityKey: String { "assistant.activity.stock" }
    public var parameters: [ToolParameter] { [] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let projects = await stock.projects()
        guard !projects.isEmpty else { return ToolResult(.make("assistant.stock.projects.none")) }
        return ToolResult(lines: projects.map { project in
            let title = project.number.isEmpty ? project.name : "\(project.number) \u{00B7} \(project.name)"
            return .make("assistant.stock.projects.line", title, project.status, String(project.lines), String(project.shortages))
        })
    }
}
