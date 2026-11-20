import Foundation

public struct ListStockLinksTool: ToolPort {
    private let stock: any StockDetailPort

    public init(stock: any StockDetailPort) {
        self.stock = stock
    }

    public static let toolName = "list_stock_links"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .catalogEstimate }
    public var kit: ToolKit { .stock }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var activityKey: String { "assistant.activity.stock" }
    public var parameters: [ToolParameter] { [ToolParameter("position", kind: .integer, required: true), ToolParameter("kind")] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let position = input.integer("position") else { return .failure("assistant.stock.item.noPosition") }
        let found = await stock.links(of: position, kind: input.optionalText("kind"), limit: .max)
        guard !found.isEmpty else { return ToolResult(.make("assistant.stock.links.none", String(position))) }
        return ToolResult(lines: found.map(StockDetailEngine.linkLine))
    }
}
