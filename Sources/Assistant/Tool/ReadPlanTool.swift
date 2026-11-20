import Foundation

public struct ReadPlanTool: ToolPort {
    private let draws: any DrawsPort

    public init(draws: any DrawsPort) {
        self.draws = draws
    }

    public static let toolName = "read_plan"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .projects }
    public var kit: ToolKit { .draws }
    public var parameters: [ToolParameter] { [] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let plan = await draws.plan() else { return .failure("assistant.draws.none") }
        return ToolResult(lines: PlanLines.describe(plan))
    }
}
