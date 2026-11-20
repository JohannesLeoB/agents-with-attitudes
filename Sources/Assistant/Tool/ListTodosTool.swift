import Foundation

public struct ListTodosTool: ToolPort {
    private let todos: any TodosPort

    public init(todos: any TodosPort) {
        self.todos = todos
    }

    public static let toolName = "list_todos"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .todos }
    public var kit: ToolKit { .notes }
    public var manifestID: String { "ASSISTANT_TASKS" }
    public var activityKey: String { "assistant.activity.todos" }
    public var parameters: [ToolParameter] { [ToolParameter("open_only", kind: .boolean), ToolParameter("all", kind: .boolean)] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let openOnly = input.flag("open_only")
        do {
            let all = input.flag("all") || scope.projectID == nil
            var found = all ? try await todos.all() : try await todos.scoped(to: scope.projectID)
            if openOnly { found = found.filter { !$0.done } }
            guard found.isEmpty == false else {
                return ToolResult(.make(openOnly ? "assistant.todos.noneOpen" : "assistant.todos.none"))
            }
            return ToolResult(lines: found.map { todo in
                var parts: [Phrase] = [.raw("\(todo.done ? "\u{2713}" : "\u{25CB}") [\(todo.ref)] \(todo.title)")]
                if let project = todo.projectID { parts.append(.make("assistant.common.projectTag", project)) }
                if let date = todo.dueDate { parts.append(.make("assistant.todos.due", ListingEngine.shortDay(date))) }
                return .join(parts, "")
            })
        } catch {
            return .failure("assistant.todos.loadFailed", error.localizedDescription)
        }
    }
}
