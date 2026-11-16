import Assistant
import Foundation
import Hub
import XCTest
@testable import ClickUp

private final class Script: @unchecked Sendable {
    private let lock = NSLock()
    private var replies: [(Int, String)]
    private var sent: [URLRequest] = []

    init(_ replies: [(Int, String)]) { self.replies = replies }

    func next(_ request: URLRequest) -> (Int, String) {
        lock.lock(); defer { lock.unlock() }
        sent.append(request)
        return replies.isEmpty ? (200, "{}") : replies.removeFirst()
    }

    var requests: [URLRequest] {
        lock.lock(); defer { lock.unlock() }
        return sent
    }
}

private struct FakeHttp: HttpPort {
    let script: Script

    init(_ replies: [(Int, String)] = []) { script = Script(replies) }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let (status, body) = script.next(request)
        return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }

    func lines(for request: URLRequest) async throws -> (AsyncThrowingStream<String, any Error>, URLResponse) {
        throw ClickUpFailure.invalidResponse
    }
}

private struct FakeCredentials: CredentialsPort {
    var value: Credentials? = Credentials(token: "tok")

    func load() throws -> Credentials? { value }
}

private func client(_ replies: [(Int, String)]) -> (ClickUpClient, Script) {
    let http = FakeHttp(replies)
    return (ClickUpClient(credentials: FakeCredentials(), http: http), http.script)
}

private let taskJSON = """
{"id":"t1","name":"Planen","status":{"status":"open","type":"open"},"due_date":"1700000000000","due_date_time":true,
"start_date":"1690000000000","priority":{"priority":"Urgent"},
"assignees":[{"id":11,"username":"ann"},{"id":12,"username":"bob"}],
"custom_fields":[{"name":"project_phase","value":2},{"name":"other","value":"x"}],
"custom_item_id":1,"tags":[{"name":"a"},{"name":"b"}]}
"""

final class ClickUpTests: XCTestCase {
    func testTasksMapEveryField() async throws {
        let (api, script) = client([(200, #"{"tasks":[\#(taskJSON)]}"#)])
        let tasks = try await api.tasks(listID: "L 1")
        XCTAssertEqual(tasks.count, 1)
        let task = tasks[0]
        XCTAssertEqual(task.id, "t1")
        XCTAssertEqual(task.status, "open")
        XCTAssertEqual(task.dueDate, Date(timeIntervalSince1970: 1_700_000_000))
        XCTAssertEqual(task.startDate, Date(timeIntervalSince1970: 1_690_000_000))
        XCTAssertEqual(task.assignee, "ann")
        XCTAssertEqual(task.assigneeID, "11")
        XCTAssertEqual(task.assigneeIDs, ["11", "12"])
        XCTAssertEqual(task.assigneeNames, ["11": "ann", "12": "bob"])
        XCTAssertTrue(task.isUrgent)
        XCTAssertEqual(task.priority, .urgent)
        XCTAssertEqual(task.projectPhase, .planning)
        XCTAssertTrue(task.hasCustomFields)
        XCTAssertTrue(task.isMilestone)
        XCTAssertEqual(task.tags, ["a", "b"])
        XCTAssertEqual(task.dueHasTime, true)
        XCTAssertFalse(task.isDone)
        let request = script.requests[0]
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "tok")
        let url = request.url!.absoluteString
        XCTAssertTrue(url.hasPrefix("https://api.clickup.com/api/v2/list/L%201/task?"))
        XCTAssertTrue(url.contains("archived=false"))
        XCTAssertTrue(url.contains("include_closed=false"))
        XCTAssertTrue(url.contains("subtasks=false"))
        XCTAssertTrue(url.contains("page=0"))
    }
}
