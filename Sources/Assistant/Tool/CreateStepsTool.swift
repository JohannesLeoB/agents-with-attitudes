import Foundation

public struct CreateStepsTool: ToolPort {
    private let store: any StepPort

    public init(store: any StepPort) {
        self.store = store
    }

    public static let toolName = "create_steps"

    public var name: String { Self.toolName }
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
