import Foundation

public struct ProposeCartItemTool: ToolPort {
    private let projects: any ProjectListPort
    private let stock: any StockDetailPort

    public init(projects: any ProjectListPort, stock: any StockDetailPort) {
        self.projects = projects
        self.stock = stock
    }

    public static let toolName = "propose_cart_item"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .propose }
    public var privacy: PrivacyCategory { .projects }
    public var kit: ToolKit { .projects }
    public var parameters: [ToolParameter] {
        [ToolParameter("project", required: true), ToolParameter("position", kind: .integer, required: true),
         ToolParameter("quantity", kind: .integer)]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let query = input.text("project")
        let pick = ProjectPickEngine.pick(query, focused: scope.projectID, in: await projects.projects())
        guard case .one(let entry) = pick else { return ProjectPickEngine.failure(pick, query: query) ?? .failure("assistant.projects.none") }
        guard let position = input.integer("position") else { return .failure("assistant.stock.item.noPosition") }
        guard let detail = await stock.detail(position: position) else { return .failure("assistant.stock.item.notFound", String(position)) }
        guard let place = await stock.place() else { return .failure("assistant.cart.noStash") }
        let quantity = max(input.integer("quantity") ?? 1, 1)
        let item = CartPlacement(project: entry.id, projectName: entry.title, place: place, position: position, name: detail.name,
                                 quantity: quantity)
        let title = "\(quantity)\u{00D7} #\(position) \(detail.name)"
        return ToolResult(.make("assistant.cart.waiting", title, entry.title),
                          cards: [.proposal(Proposal(action: .cartItem(item), title: title, detail: entry.title))])
    }
}
