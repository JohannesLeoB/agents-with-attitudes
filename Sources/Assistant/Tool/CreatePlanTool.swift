import Foundation

public struct CreatePlanTool: ToolPort {
    private let plans: any PlanPort

    public init(plans: any PlanPort) {
        self.plans = plans
    }

    public var name: String { "create_plan" }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .earth }
    public var kit: ToolKit { .workbench }
    public var parameters: [ToolParameter] { [ToolParameter("steps", required: true)] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let conversation = scope.conversation else { return .failure("assistant.plan.noConversation") }
        let steps = (input.values["steps"] ?? "").components(separatedBy: .newlines).map(Self.clean).filter { $0.isEmpty == false }
        guard steps.isEmpty == false else { return .failure("assistant.plan.empty") }
        let plan = steps.map { PlanStep(text: $0) }
        do {
            try await plans.setPlan(plan, for: conversation)
        } catch {
            return .failure("assistant.plan.unsaved")
        }
        return ToolResult(lines: [.make("assistant.plan.created", String(plan.count)), .raw(PlanStep.render(plan))])
    }

    static func clean(_ line: String) -> String {
        var text = line.trimmingCharacters(in: .whitespaces)
        for prefix in ["- ", "* ", "[ ] "] where text.hasPrefix(prefix) {
            text = String(text.dropFirst(prefix.count))
        }
        return text.trimmingCharacters(in: .whitespaces)
    }
}

public struct UpdatePlanTool: ToolPort {
    private let plans: any PlanPort

    public init(plans: any PlanPort) {
        self.plans = plans
    }

    public var name: String { "update_plan" }
    public var documented: Bool { false }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .earth }
    public var kit: ToolKit { .workbench }
    public var parameters: [ToolParameter] {
        [ToolParameter("step", kind: .integer, required: true), ToolParameter("status", required: true)]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let conversation = scope.conversation else { return .failure("assistant.plan.noConversation") }
        guard let state = PlanStep.State(rawValue: input.text("status").lowercased()) else {
            return .failure("assistant.plan.badStatus", input.text("status"))
        }
        var plan = await plans.plan(for: conversation)
        guard let step = input.integer("step"), plan.indices.contains(step - 1) else {
            return .failure("assistant.plan.noStep", input.text("step"), String(plan.count))
        }
        plan[step - 1].state = state
        do {
            try await plans.setPlan(plan, for: conversation)
        } catch {
            return .failure("assistant.plan.unsaved")
        }
        return ToolResult(lines: [.make("assistant.plan.updated", String(step), state.rawValue), .raw(PlanStep.render(plan))])
    }
}
