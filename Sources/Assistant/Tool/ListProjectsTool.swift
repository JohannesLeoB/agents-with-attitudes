import Foundation

public struct ListProjectsTool: ToolPort {
    private let projects: any ProjectListPort

    public init(projects: any ProjectListPort) {
        self.projects = projects
    }

    public static let toolName = "list_projects"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .projects }
    public var kit: ToolKit { .projects }
    public var parameters: [ToolParameter] { [ToolParameter("query")] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let query = input.text("query").lowercased()
        let all = await projects.projects()
        let match = query.isEmpty ? all : all.filter {
            $0.projectNumber.lowercased().contains(query)
                || $0.title.lowercased().contains(query)
                || ($0.customerName?.lowercased().contains(query) ?? false)
        }
        guard match.isEmpty == false else {
            return ToolResult(query.isEmpty ? .make("assistant.projects.none") : .make("assistant.projects.noMatch", query))
        }
        let rows: [Phrase] = match.prefix(ListingEngine.rowLimit).map { entry in
            var parts: [Phrase] = [.raw("\u{2022} \(entry.projectNumber.isEmpty ? "\u{2013}" : entry.projectNumber) | \(entry.title)")]
            if let customer = entry.customerName, customer.isEmpty == false { parts.append(.raw(" | \(customer)")) }
            if let phase = entry.phase, phase.isEmpty == false { parts.append(.make("assistant.projects.phase", phase)) }
            if let budget = ListingEngine.money(entry.budget) { parts.append(.make("assistant.projects.budget", budget)) }
            return .join(parts, "")
        }
        return ToolResult(lines: ListingEngine.clip(rows, total: match.count))
    }
}
