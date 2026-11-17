import Foundation

public struct ReadPlanTool: ToolPort {
    private let draws: any DrawsPort

    public init(draws: any DrawsPort) {
        self.draws = draws
    }

    public var name: String { "read_plan" }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .projects }
    public var kit: ToolKit { .draws }
    public var parameters: [ToolParameter] { [] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let plan = await draws.plan() else { return .failure("assistant.draws.none") }
        return ToolResult(lines: PlanLines.describe(plan))
    }
}

enum PlanLines {
    static func describe(_ plan: DrawsPlanView) -> [Phrase] {
        let dash = DrawsLines.dash
        let layouts = plan.layouts.map { layout in
            Phrase.join([.raw(layout.id + " = "), .key("draws.layout." + layout.id, []), .raw(" (" + layout.views.joined(separator: ", ") + ")")], "")
        }
        var lines: [Phrase] = [
            .make("assistant.plan.sheet", plan.variant, plan.stage, plan.stages.joined(separator: ", "), plan.sheet.isEmpty ? dash : plan.sheet,
                  plan.format.isEmpty ? dash : plan.format, plan.size, plan.scale.isEmpty ? dash : plan.scale),
            .make(plan.comparing ? "assistant.plan.comparing" : "assistant.plan.layout", plan.layout),
            .join([.make("assistant.plan.layouts"), .join(layouts, "; ")], " "),
            .make("assistant.plan.look", String(plan.azimuth), String(plan.elevation), plan.accent.isEmpty ? DrawsMaterialInfo.none : plan.accent),
        ]
        if !plan.fronts.isEmpty {
            let fronts = plan.fronts.map { $0.id + " = " + $0.zone + ", " + String($0.cabinet + 1) + ", " + $0.name }
            lines.append(.make("assistant.plan.fronts", fronts.joined(separator: "; ")))
        }
        if plan.defects.isEmpty {
            lines.append(.make("assistant.plan.defects.none"))
        } else {
            lines.append(.join([.make("assistant.plan.defects"), .join(plan.defects.map(defect), "; ")], " "))
        }
        return lines
    }

    static func defect(_ defect: DrawsDefect) -> Phrase {
        switch defect {
        case .pack(let name): .make("assistant.plan.defect.pack", name)
        case .noSheet: .make("assistant.plan.defect.noSheet")
        case .empty: .make("assistant.plan.defect.empty")
        case .failed(let zone, let reason): .make("assistant.plan.defect.failed", zone, reason)
        case .misfit(let zone, let view): .make("assistant.plan.defect.misfit", zone, view)
        case .drawing(let zone, let note): .make("assistant.plan.defect.drawing", zone, note)
        case .overlap(let zone, let parts): .make("assistant.plan.defect.overlap", zone, parts.joined(separator: ", "))
        case .cycle(let zone, let parts): .make("assistant.plan.defect.cycle", zone, parts.joined(separator: ", "))
        }
    }
}
