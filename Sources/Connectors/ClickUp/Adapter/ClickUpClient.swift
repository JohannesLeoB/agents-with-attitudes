import Core
import Foundation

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

    public func lists() async throws -> [ClickUpList] {
        var found: [ClickUpList] = []
        for team in try ClickUpResponseParser.teams(from: try await send("GET", ["team"])) {
            let archived = [URLQueryItem(name: "archived", value: "false")]
            for space in try ClickUpResponseParser.spaces(from: try await send("GET", ["team", team.id, "space"], query: archived)) {
                let place = Format.join([team.name, space.name])
                for folder in try ClickUpResponseParser.folders(from: try await send("GET", ["space", space.id, "folder"], query: archived)) {
                    found += folder.lists.map { ClickUpList(id: $0.id, name: $0.name, place: Format.join([place, folder.name])) }
                }
                found += try ClickUpResponseParser.lists(from: try await send("GET", ["space", space.id, "list"], query: archived))
                    .map { ClickUpList(id: $0.id, name: $0.name, place: place) }
            }
        }
        return found
    }

    public func statuses(listID: String) async throws -> [String] {
        try ClickUpResponseParser.statuses(from: try await send("GET", ["list", listID]))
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
        let encoded = path.map { $0.addingPercentEncoding(withAllowedCharacters: CharacterSet.urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? $0 }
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
