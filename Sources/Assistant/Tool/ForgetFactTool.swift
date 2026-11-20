import Foundation

public struct ForgetFactTool: ToolPort {
    private let memory: MemoryStore

    public init(memory: MemoryStore) {
        self.memory = memory
    }

    public var name: String { "forget_fact" }
    public var sharesPrompt: Bool { true }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .earth }
    public var kit: ToolKit { .workbench }
    public var parameters: [ToolParameter] { [ToolParameter("name", required: true)] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let name = input.text("name")
        do {
            return try memory.forget(name)
                ? ToolResult(.make("assistant.memory.forgotten", name))
                : .failure("assistant.memory.unknown", name)
        } catch {
            return .failure("assistant.memory.unsaved", error.localizedDescription)
        }
    }
}
