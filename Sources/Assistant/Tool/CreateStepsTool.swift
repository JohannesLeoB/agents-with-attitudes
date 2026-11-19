import Foundation

public struct CreateStepsTool: ToolPort {
    private let store: any StepPort

    public init(store: any StepPort) {
        self.store = store
    }

    public var name: String { "create_steps" }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .earth }
    public var kit: ToolKit { .workbench }
    public var parameters: [ToolParameter] { [ToolParameter("steps", required: true)] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let conversation = scope.conversation else { return .failure("assistant.steps.noConversation") }
        let texts = (input.values["steps"] ?? "").components(separatedBy: .newlines).map(Self.clean).filter { $0.isEmpty == false }
        guard texts.isEmpty == false else { return .failure("assistant.steps.empty") }
        let steps = texts.map { Step(text: $0) }
        do {
            try await store.setSteps(steps, for: conversation)
        } catch {
            return .failure("assistant.steps.unsaved")
        }
        return ToolResult(lines: [.make("assistant.steps.created", String(steps.count)), .raw(Step.render(steps))])
    }

    static func clean(_ line: String) -> String {
        var text = line.trimmingCharacters(in: .whitespaces)
        for prefix in ["- ", "* ", "[ ] "] where text.hasPrefix(prefix) {
            text = String(text.dropFirst(prefix.count))
        }
        return text.trimmingCharacters(in: .whitespaces)
    }
}

public struct UpdateStepsTool: ToolPort {
    private let store: any StepPort

    public init(store: any StepPort) {
        self.store = store
    }

    public var name: String { "update_steps" }
    public var documented: Bool { false }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .earth }
    public var kit: ToolKit { .workbench }
    public var parameters: [ToolParameter] {
        [ToolParameter("step", kind: .integer, required: true), ToolParameter("status", required: true)]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let conversation = scope.conversation else { return .failure("assistant.steps.noConversation") }
        guard let state = Step.State(rawValue: input.text("status").lowercased()) else {
            return .failure("assistant.steps.badStatus", input.text("status"))
        }
        var steps = await store.steps(for: conversation)
        guard let step = input.integer("step"), steps.indices.contains(step - 1) else {
            return .failure("assistant.steps.noStep", input.text("step"), String(steps.count))
        }
        steps[step - 1].state = state
        do {
            try await store.setSteps(steps, for: conversation)
        } catch {
            return .failure("assistant.steps.unsaved")
        }
        return ToolResult(lines: [.make("assistant.steps.updated", String(step), state.rawValue), .raw(Step.render(steps))])
    }
}
