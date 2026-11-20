import Assistant
import Core
import Foundation
import Hub

public struct ClickUpClient: ReadPort, WritePort {
    static let endpoint = "https://api.clickup.com/api/v2"
    static let pageSize = 100

    private let credentials: any CredentialsPort
    private let http: any HttpPort

    public init(credentials: any CredentialsPort, http: any HttpPort) {
        self.credentials = credentials
        self.http = http
    }

    public func tasks(listID: String, includeClosed: Bool) async throws -> [ClickUpTask] {
        var all: [ClickUpTask] = []
        var page = 0
        while true {
            let query = [
                URLQueryItem(name: "archived", value: "false"),
                URLQueryItem(name: "include_closed", value: String(includeClosed)),
                URLQueryItem(name: "subtasks", value: "false"),
                URLQueryItem(name: "page", value: String(page)),
            ]
            let batch = try ClickUpResponseParser.tasks(from: try await send("GET", ["list", listID, "task"], query: query))
            all += batch
            if batch.count < Self.pageSize { break }
            page += 1
        }
        return all
    }

    public func listMembers(listID: String) async throws -> [Member] {
        try ClickUpResponseParser.members(from: try await send("GET", ["list", listID, "member"]))
    }

    func currentUser() async throws -> Member {
        try ClickUpResponseParser.user(from: try await send("GET", ["user"]))
    }

    public func createTask(listID: String, name: String, content: String?) async throws -> String {
        var body: [String: Any] = ["name": name]
        if let content, content.isEmpty == false { body["content"] = content }
        return try ClickUpResponseParser.createdID(from: try await send("POST", ["list", listID, "task"], body: body))
    }

    public func setStatus(taskID: String, status: String) async throws {
        _ = try await send("PUT", ["task", taskID], body: ["status": status])
    }

    public func updateTask(taskID: String, name: String?, dueDate: Date?, priority: Priority?) async throws {
        var body: [String: Any] = [:]
        if let name, name.isEmpty == false { body["name"] = name }
        if let dueDate { body["due_date"] = Self.milliseconds(dueDate) }
        if let priority { body["priority"] = priority.nativeValue }
        guard body.isEmpty == false else { return }
        _ = try await send("PUT", ["task", taskID], body: body)
    }

    public func assign(taskID: String, memberID: String) async throws {
        guard let member = Int(memberID) else { throw ClickUpFailure.invalidResponse }
        _ = try await send("PUT", ["task", taskID], body: ["assignees": ["add": [member], "rem": [Int]()]])
    }

    private func send(_ method: String, _ path: [String], query: [URLQueryItem] = [], body: [String: Any]? = nil) async throws -> Data {
        guard let held = try? credentials.load() else { throw ClickUpFailure.notConnected }
        let encoded = path.map { $0.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? $0 }
        guard var components = URLComponents(string: Self.endpoint + "/" + encoded.joined(separator: "/")) else {
            throw ClickUpFailure.invalidResponse
        }
        if query.isEmpty == false { components.queryItems = query }
        guard let url = components.url else { throw ClickUpFailure.invalidResponse }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(held.token, forHTTPHeaderField: "Authorization")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await http.data(for: request)
        guard let status = response as? HTTPURLResponse else { throw ClickUpFailure.invalidResponse }
        guard (200...299).contains(status.statusCode) else { throw ClickUpFailure.http(status.statusCode) }
        return data
    }

    private static func milliseconds(_ date: Date) -> Int {
        Int(date.timeIntervalSince1970 * 1000)
    }
}

public struct TaskBoardClient: TaskBoardPort {
    private let read: any ReadPort
    private let write: any WritePort

    public init(read: any ReadPort, write: any WritePort) {
        self.read = read
        self.write = write
    }

    public func openTasks(listID: String) async throws -> [TaskItem] {
        try await translated {
            try await read.tasks(listID: listID).map {
                TaskItem(id: $0.id, name: $0.name, status: $0.status, isUrgent: $0.isUrgent, dueDate: $0.dueDate,
                         assignee: $0.assignee)
            }
        }
    }

    public func members(listID: String) async throws -> [TaskMember] {
        try await translated {
            try await read.listMembers(listID: listID).map { TaskMember(id: $0.id, username: $0.username) }
        }
    }

    @discardableResult
    public func apply(_ draft: ClickUpChangeDraft) async throws -> String {
        try await translated {
            switch draft.intent {
            case .create:
                let id = try await write.createTask(listID: draft.listID, name: draft.taskName, content: nil)
                if let due = draft.dueDate { try await write.updateTask(taskID: id, name: nil, dueDate: due, priority: nil) }
                return id
            case .status:
                let id = try Self.taskID(draft)
                try await write.setStatus(taskID: id, status: draft.status ?? "")
                return id
            case .dueDate:
                let id = try Self.taskID(draft)
                try await write.updateTask(taskID: id, name: nil, dueDate: draft.dueDate, priority: nil)
                return id
            case .assign:
                let id = try Self.taskID(draft)
                try await write.assign(taskID: id, memberID: draft.memberID ?? "")
                return id
            }
        }
    }

    private static func taskID(_ draft: ClickUpChangeDraft) throws -> String {
        guard let id = draft.taskID, id.isEmpty == false else { throw ClickUpFailure.invalidResponse }
        return id
    }

    private func translated<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch ClickUpFailure.notConnected {
            throw PortFailure.notConnected
        } catch let failure as ClickUpFailure {
            throw PortFailure.failed(failure.detail)
        }
    }
}

public struct ClickUpCheck: ConnectionCheckPort {
    private let http: any HttpPort

    public init(http: any HttpPort) {
        self.http = http
    }

    public var catalogID: String { "clickup" }

    public func check(_ values: KeyValues) async throws -> String? {
        let client = ClickUpClient(credentials: HeldCredentials(credentials: Credentials(token: values["token"])), http: http)
        do {
            return try await client.currentUser().username
        } catch let failure as ClickUpFailure {
            throw Self.translate(failure)
        }
    }

    static func translate(_ failure: ClickUpFailure) -> any Error {
        switch failure {
        case .http(let code): StatusFailure(status: code)
        case .invalidResponse, .decoding: ShapeFailure()
        default: failure
        }
    }

    private struct HeldCredentials: CredentialsPort {
        let credentials: Credentials

        func load() throws -> Credentials? { credentials }
    }

    private struct StatusFailure: StatusErrorPort {
        let status: Int
    }

    private struct ShapeFailure: ShapeErrorPort {}
}
