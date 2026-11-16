import Assistant
import Foundation
import Hub
import XCTest
@testable import Clockodo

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

    init(_ replies: [(Int, String)]) { script = Script(replies) }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let (status, body) = script.next(request)
        return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }

    func lines(for request: URLRequest) async throws -> (AsyncThrowingStream<String, any Error>, URLResponse) {
        throw RequestFailure.invalidResponse
    }
}

private struct FakeCredentials: CredentialsPort {
    var value: Credentials? = Credentials(email: "a@x", key: "k1")

    func load() throws -> Credentials? { value }
}

private let now = Date(timeIntervalSince1970: 1_700_000_000)

private func client(_ replies: [(Int, String)]) -> (ClockodoClient, Script) {
    let http = FakeHttp(replies)
    return (ClockodoClient(credentials: FakeCredentials(), http: http, userID: nil, clock: { now }), http.script)
}

private func entryJSON(_ id: Int, customer: Int = 1, activity: Int = 9, since: String = "2023-11-14T10:00:00Z",
                       duration: Int? = 3600, billable: Int? = 1, text: String? = nil) -> String {
    var fields = [#""id":\#(id)"#, #""customers_id":\#(customer)"#, #""services_id":\#(activity)"#, #""time_since":"\#(since)""#]
    if let duration { fields.append(#""duration":\#(duration)"#) }
    if let billable { fields.append(#""billable":\#(billable)"#) }
    if let text { fields.append(#""text":"\#(text)""#) }
    return "{" + fields.joined(separator: ",") + "}"
}

private func page(_ key: String, _ items: [String], pages: Int = 1) -> String {
    #"{"\#(key)":[\#(items.joined(separator: ","))],"paging":{"count_pages":\#(pages)}}"#
}

final class ClockodoTests: XCTestCase {
    func testEntriesQueryAndMapping() async throws {
        let (api, script) = client([(200, page("entries", [entryJSON(4, billable: 0, text: "hi"), entryJSON(5, duration: nil, billable: nil)]))])
        let entries = try await api.entries(since: Date(timeIntervalSince1970: 0), until: now, userID: 77)
        XCTAssertEqual(entries.count, 2)
        XCTAssertEqual(entries[0], TimeEntry(
            id: 4, customerID: 1, projectID: nil, activityID: 9, text: "hi", start: Date(timeIntervalSince1970: 1_699_956_000),
            seconds: 3600, billable: false))
        XCTAssertEqual(entries[1].seconds, 0)
        XCTAssertTrue(entries[1].billable)
        let query = script.requests[0].url!.absoluteString
        XCTAssertTrue(query.contains("time_since=1970-01-01T00:00:00Z"))
        XCTAssertTrue(query.contains("time_until=2023-11-14T22:13:20Z"))
        XCTAssertTrue(query.contains("filter%5Busers_id%5D=77") || query.contains("filter[users_id]=77"))
    }
}
