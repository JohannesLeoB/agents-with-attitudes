import Foundation

public struct RememberFactTool: ToolPort {
    private let memory: MemoryStore

    public init(memory: MemoryStore) {
        self.memory = memory
    }

    public var name: String { "remember_fact" }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .earth }
    public var kit: ToolKit { .workbench }
    public var parameters: [ToolParameter] { [ToolParameter("name", required: true), ToolParameter("fact", required: true)] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let name = input.text("name")
        let fact = input.text("fact")
        guard name.isEmpty == false, fact.isEmpty == false else { return .failure("assistant.memory.empty") }
        do {
            let file = try memory.remember(name, fact: fact)
            return ToolResult(.make("assistant.memory.remembered", name, file))
        } catch {
            return .failure("assistant.memory.unsaved", error.localizedDescription)
        }
    }
}

public struct ForgetFactTool: ToolPort {
    private let memory: MemoryStore

    public init(memory: MemoryStore) {
        self.memory = memory
    }

    public var name: String { "forget_fact" }
    public var documented: Bool { false }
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
