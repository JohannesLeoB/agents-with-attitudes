import Foundation

public struct ChangePlanTool: ToolPort {
    private let draws: any DrawsPort

    public init(draws: any DrawsPort) {
        self.draws = draws
    }

    public static let toolName = "change_plan"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .projects }
    public var kit: ToolKit { .draws }
    public var parameters: [ToolParameter] {
        [ToolParameter("layout"), ToolParameter("azimuth", kind: .number), ToolParameter("elevation", kind: .number), ToolParameter("accent"),
         ToolParameter("stage")]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let before = await draws.plan() else { return .failure("assistant.draws.none") }
        var change = DrawsPlanChange(azimuth: input.number("azimuth"), elevation: input.number("elevation"))
        if let layout = input.optionalText("layout")?.lowercased() {
            guard before.layouts.contains(where: { $0.id == layout }) else {
                return .failure("assistant.draws.unknownValue", layout, before.layouts.map(\.id).joined(separator: ", "))
            }
            change.layout = layout
        }
        if let accent = input.optionalText("accent") {
            let allowed = before.fronts.map(\.id) + [DrawsMaterialInfo.none]
            guard let known = allowed.first(where: { $0.lowercased() == accent.lowercased() }) else {
                return .failure("assistant.draws.unknownValue", accent, allowed.joined(separator: ", "))
            }
            change.accent = known == DrawsMaterialInfo.none ? "" : known
        }
        if let stage = input.optionalText("stage")?.lowercased() {
            guard before.stages.contains(stage) else { return .failure("assistant.draws.unknownValue", stage, before.stages.joined(separator: ", ")) }
            change.stage = stage
        }
        guard change.layout != nil || change.azimuth != nil || change.elevation != nil || change.accent != nil || change.stage != nil else {
            return .failure("assistant.draws.missing", "layout, azimuth, elevation, accent, stage")
        }
        guard let after = await draws.change(change) else { return .failure("assistant.draws.none") }
        return ToolResult(lines: PlanLines.describe(after))
    }
}
