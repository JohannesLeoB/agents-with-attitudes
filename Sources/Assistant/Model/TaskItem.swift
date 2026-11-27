import Foundation

public struct TaskItem: Sendable, Equatable {
    public let id: String
    public let name: String
    public let status: String
    let isUrgent: Bool
    public let dueDate: Date?
    let assignee: String?

    public init(id: String, name: String, status: String, isUrgent: Bool = false, dueDate: Date? = nil,
                assignee: String? = nil) {
        self.id = id
        self.name = name
        self.status = status
        self.isUrgent = isUrgent
        self.dueDate = dueDate
        self.assignee = assignee
    }
}

public struct ProjectTaskList: Sendable, Equatable {
    let projectID: String
    let projectNumber: String
    let title: String
    let listID: String

    public init(projectID: String, projectNumber: String, title: String, listID: String) {
        self.projectID = projectID
        self.projectNumber = projectNumber
        self.title = title
        self.listID = listID
    }
}

extension ProjectTaskList {
    var label: String { projectNumber.isEmpty ? projectID : projectNumber }

    func named(_ wanted: String) -> Bool {
        [projectID, projectNumber].contains { !$0.isEmpty && $0.caseInsensitiveCompare(wanted) == .orderedSame }
    }
}
