import Foundation

public struct ReadConfiguratorTool: ToolPort {
    private let draws: any DrawsPort

    public init(draws: any DrawsPort) {
        self.draws = draws
    }

    public static let toolName = "read_configurator"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .projects }
    public var kit: ToolKit { .draws }
    public var parameters: [ToolParameter] { [] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let view = await draws.view() else { return .failure("assistant.draws.none") }
        return ToolResult(lines: DrawsLines.describe(view))
    }
}
