import Foundation

public struct ProposeClickUpChangeTool: ToolPort {
    private let board: any TaskBoardPort
    private let projects: any ProjectListPort

    public init(board: any TaskBoardPort, projects: any ProjectListPort) {
        self.board = board
        self.projects = projects
    }

    public static let toolName = "propose_clickup_change"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .propose }
    public var privacy: PrivacyCategory { .clickUp }
    public var kit: ToolKit { .projects }
    public var manifestID: String { "CLICKUP_TASKS" }
    public var parameters: [ToolParameter] {
        [
            ToolParameter("action", required: true),
            ToolParameter("task", required: true),
            ToolParameter("status"),
            ToolParameter("due"),
            ToolParameter("assignee"),
            ToolParameter("project"),
        ]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let action = input.text("action").lowercased()
        let taskName = input.text("task")
        guard taskName.isEmpty == false else { return .failure("assistant.change.noTaskName") }

        let project = input.text("project")
        let lists = await projects.taskLists()
        let scoped = lists.first(where: { $0.projectID == scope.projectID })
        var listID = scoped?.listID ?? ""
        var projectNumber = scoped?.label ?? scope.projectID ?? ""
        if project.isEmpty == false {
            let match = lists.filter {
                $0.named(project)
                    || $0.title.localizedCaseInsensitiveContains(project)
            }
            guard match.count == 1, let ref = match.first else {
                return match.isEmpty
                    ? .failure("assistant.change.noProject", project)
                    : .failure("assistant.change.manyProjects", project, match.map(\.label).joined(separator: ", "))
            }
            listID = ref.listID
            projectNumber = ref.label
        }
        guard listID.isEmpty == false else { return .failure("assistant.change.noList") }

        let dueText = input.text("due")
        let dueDate = dueText.isEmpty ? nil : ToolInput.moment(dueText)?.date
        if dueText.isEmpty == false, dueDate == nil { return .failure("assistant.change.badDate") }

        if action == "create" {
            let draft = ClickUpChangeDraft(intent: .create, listID: listID, projectNumber: projectNumber,
                                           taskName: taskName, dueDate: dueDate)
            return ToolResult(.make("assistant.change.createReady", taskName), cards: [.proposal(Proposal(action: .taskChange(draft), title: draft.taskName, detail: draft.projectNumber))])
        }

        let tasks: [TaskItem]
        do {
            tasks = try await board.openTasks(listID: listID)
        } catch PortFailure.notConnected {
            return .notConnected("clickup")
        } catch {
            return .failure("assistant.tasks.failed", PortFailure.detail(of: error))
        }
        let matching = tasks.filter { $0.name.localizedCaseInsensitiveContains(taskName) }
        guard matching.count == 1, let task = matching.first else {
            return matching.isEmpty
                ? .failure("assistant.change.noTask", taskName)
                : .failure("assistant.change.manyTasks", matching.prefix(8).map(\.name).joined(separator: " \u{00B7} "))
        }

        switch action {
        case "status":
            let status = input.text("status")
            guard status.isEmpty == false else { return .failure("assistant.change.noStatus") }
            let draft = ClickUpChangeDraft(intent: .status, listID: listID, projectNumber: projectNumber,
                                           taskID: task.id, taskName: task.name, status: status)
            return ToolResult(.make("assistant.change.statusReady", task.name, status), cards: [.proposal(Proposal(action: .taskChange(draft), title: draft.taskName, detail: draft.projectNumber))])
        case "due":
            guard let dueDate else { return .failure("assistant.change.noDue") }
            let draft = ClickUpChangeDraft(intent: .dueDate, listID: listID, projectNumber: projectNumber,
                                           taskID: task.id, taskName: task.name, dueDate: dueDate)
            return ToolResult(.make("assistant.change.dueReady", task.name, dueText), cards: [.proposal(Proposal(action: .taskChange(draft), title: draft.taskName, detail: draft.projectNumber))])
        case "assign":
            return await assign(input, listID: listID, projectNumber: projectNumber, task: task)
        default:
            return .failure("assistant.change.unknownAction")
        }
    }

    private func assign(_ input: ToolInput, listID: String, projectNumber: String, task: TaskItem) async -> ToolResult {
        let who = input.text("assignee")
        guard who.isEmpty == false else { return .failure("assistant.change.noAssignee") }
        let members: [TaskMember]
        do {
            members = try await board.members(listID: listID)
        } catch {
            return .failure("assistant.change.membersFailed", PortFailure.detail(of: error))
        }
        let matching = members.filter { $0.username.localizedCaseInsensitiveContains(who) }
        guard matching.count == 1, let member = matching.first else {
            return matching.isEmpty
                ? .failure("assistant.change.noMember", who, members.prefix(12).map(\.username).joined(separator: " \u{00B7} "))
                : .failure("assistant.change.manyMembers", who, matching.map(\.username).joined(separator: " \u{00B7} "))
        }
        let draft = ClickUpChangeDraft(intent: .assign, listID: listID, projectNumber: projectNumber,
                                       taskID: task.id, taskName: task.name, memberID: member.id, memberName: member.username)
        return ToolResult(.make("assistant.change.assignReady", task.name, member.username), cards: [.proposal(Proposal(action: .taskChange(draft), title: draft.taskName, detail: draft.projectNumber))])
    }
}
