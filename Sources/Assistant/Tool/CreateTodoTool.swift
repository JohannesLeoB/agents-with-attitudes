import Foundation

public struct CreateTodoTool: ToolPort {
    private let todos: any TodosPort
    private let alarm: any AlarmPort

    public init(todos: any TodosPort, alarm: any AlarmPort) {
        self.todos = todos
        self.alarm = alarm
    }

    public static let toolName = "create_todo"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .todos }
    public var kit: ToolKit { .notes }
    public var manifestID: String { "ASSISTANT_TASKS" }
    public var activityKey: String { "assistant.activity.todos" }
    public var parameters: [ToolParameter] { [ToolParameter("title", required: true), ToolParameter("due")] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let title = input.text("title")
        guard title.isEmpty == false else { return .failure("assistant.todos.noTitle") }
        let due = input.date("due")
        if input.text("due").isEmpty == false, due == nil { return .failure("assistant.change.badDate") }
        do {
            let todo = try await todos.create(title, dueDate: due, projectID: scope.projectID, alarmActive: due != nil)
            await alarm.reschedule(todo)
            var parts: [Phrase] = [.make("assistant.todos.created", todo.ref)]
            if let project = todo.projectID { parts.append(.make("assistant.common.inProject", project)) }
            parts.append(.raw(": \(todo.title)"))
            if let date = todo.dueDate { parts.append(.make("assistant.todos.due", ListingEngine.shortDay(date))) }
            return ToolResult(.join(parts, ""))
        } catch {
            return .failure("assistant.todos.saveFailed", error.localizedDescription)
        }
    }
}
