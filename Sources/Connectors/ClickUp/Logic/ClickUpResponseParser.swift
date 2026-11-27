import Foundation

enum ClickUpResponseParser {
    static func tasks(from data: Data) throws -> [ClickUpTask] {
        try decode(TasksResponse.self, from: data).tasks.map(task(from:))
    }

    static func members(from data: Data) throws -> [Member] {
        try decode(MembersResponse.self, from: data).members.map { Member(id: String($0.id), username: $0.username ?? "") }
    }

    static func user(from data: Data) throws -> Member {
        let user = try decode(UserResponse.self, from: data).user
        return Member(id: String(user.id), username: user.username)
    }

    static let milestoneItem = 1

    static func teams(from data: Data) throws -> [Named] {
        try decode(TeamsResponse.self, from: data).teams
    }

    static func spaces(from data: Data) throws -> [Named] {
        try decode(SpacesResponse.self, from: data).spaces
    }

    static func folders(from data: Data) throws -> [Folder] {
        try decode(FoldersResponse.self, from: data).folders
    }

    static func lists(from data: Data) throws -> [Named] {
        try decode(ListsResponse.self, from: data).lists
    }

    static func statuses(from data: Data) throws -> [String] {
        try decode(ListResponse.self, from: data).statuses.sorted { $0.orderindex < $1.orderindex }.map(\.status)
    }

    struct Named: Decodable {
        var id: String
        var name: String
    }

    struct Folder: Decodable {
        var id: String
        var name: String
        var lists: [Named]
    }

    private struct TeamsResponse: Decodable { var teams: [Named] }
    private struct SpacesResponse: Decodable { var spaces: [Named] }
    private struct FoldersResponse: Decodable { var folders: [Folder] }
    private struct ListsResponse: Decodable { var lists: [Named] }

    private struct ListResponse: Decodable {
        struct Status: Decodable {
            var status: String
            var orderindex: Int
        }

        var statuses: [Status]
    }

    static func createdID(from data: Data) throws -> String {
        try decode(Created.self, from: data).id
    }

    static func date(fromEpochMillis millis: String?) -> Date? {
        guard let millis, let value = Double(millis) else { return nil }
        return Date(timeIntervalSince1970: value / 1000.0)
    }

    private static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw ClickUpFailure.decoding
        }
    }

    private static func task(from entity: TaskEntity) -> ClickUpTask {
        ClickUpTask(
            id: entity.id,
            name: entity.name,
            status: entity.status?.status ?? "",
            dueDate: date(fromEpochMillis: entity.dueDate),
            assignee: entity.assignees?.first?.username,
            isUrgent: entity.priority?.priority?.lowercased() == Priority.urgent.rawValue,
            url: entity.url.flatMap(URL.init(string:)),
            milestone: entity.customItemID == milestoneItem)
    }

    private struct Created: Decodable {
        var id: String
    }

    private struct MembersResponse: Decodable {
        struct Entry: Decodable {
            var id: Int
            var username: String?
        }

        var members: [Entry]
    }

    private struct UserResponse: Decodable {
        struct Entry: Decodable {
            var id: Int
            var username: String
        }

        var user: Entry
    }

    private struct TasksResponse: Decodable {
        var tasks: [TaskEntity]
    }

    private struct TaskEntity: Decodable {
        struct Status: Decodable {
            var status: String?
        }

        struct PriorityEntry: Decodable {
            var priority: String?
        }

        struct Assignee: Decodable {
            var username: String?
        }

        var id: String
        var name: String
        var status: Status?
        var dueDate: String?
        var priority: PriorityEntry?
        var assignees: [Assignee]?
        var url: String?
        var customItemID: Int?

        enum CodingKeys: String, CodingKey {
            case id, name, status, priority, assignees, url
            case dueDate = "due_date"
            case customItemID = "custom_item_id"
        }
    }
}
