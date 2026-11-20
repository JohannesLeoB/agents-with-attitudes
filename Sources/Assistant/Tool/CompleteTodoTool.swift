import Foundation

public struct CompleteTodoTool: ToolPort {
    private let todos: any TodosPort
    private let alarm: any AlarmPort

    public init(todos: any TodosPort, alarm: any AlarmPort) {
        self.todos = todos
        self.alarm = alarm
    }

    public static let toolName = "complete_todo"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .todos }
    public var kit: ToolKit { .notes }
    public var manifestID: String { "ASSISTANT_TASKS" }
    public var activityKey: String { "assistant.activity.todos" }
    public var parameters: [ToolParameter] { [ToolParameter("todo", required: true), ToolParameter("done")] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let query = input.text("todo")
        guard query.isEmpty == false else { return .failure("assistant.todos.whichTodo") }
        let done = input.text("done").lowercased() != "false"
        do {
            guard let todo = try await todos.setDone(matching: query, done: done, scopedTo: scope.projectID) else {
                return .failure("assistant.todos.notFound", query)
            }
            await alarm.reschedule(todo)
            return ToolResult(.make(done ? "assistant.todos.completed" : "assistant.todos.reopened", todo.ref, todo.title))
        } catch let ambiguity as MatchAmbiguity {
            return ambiguity.failure(query)
        } catch {
            return .failure("assistant.todos.updateFailed", error.localizedDescription)
        }
    }
}
