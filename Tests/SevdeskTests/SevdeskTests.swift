import Assistant
import Core
import Foundation
import Hub
@testable import Storage
import XCTest
@testable import Sevdesk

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
        throw SevdeskFailure.invalidResponse
    }
}

private struct FakeCredentials: CredentialsPort {
    var value: Credentials? = Credentials(token: "tok")

    func load() throws -> Credentials? { value }
}

private func client(_ replies: [(Int, String)]) -> (SevdeskClient, Script) {
    let http = FakeHttp(replies)
    return (SevdeskClient(credentials: FakeCredentials(), http: http), http.script)
}

final class SevdeskTests: XCTestCase {
    func testContactAndOrderMapFields() async throws {
        let (api, script) = client([
            (200, #"{"objects":[{"id":"5","name":"Ann","customerNumber":"K1"}]}"#),
            (200, #"""
            {"objects":[{"id":"7","orderNumber":"AN-1","orderType":"AN","status":"200","sumNet":"10.5","sumTax":"2",
            "sumGross":"12.5","contact":{"id":"5"},"customerInternalNote":"n","header":"h"}]}
            """#),
        ])
        let contact = try await api.contact(id: "5")
        XCTAssertEqual(contact, Sevdesk.Contact(id: "5", name: "Ann", customerNumber: "K1"))
        let orders = try await api.orders(type: "RE")
        XCTAssertEqual(orders, [
            Order(
                id: "7", orderNumber: "AN-1", orderType: "AN", rawStatus: "200", sumNet: 10.5, sumTax: 2, sumGross: 12.5,
                contactID: "5", customerInternalNote: "n", header: "h"),
        ])
        XCTAssertEqual(script.requests[0].url?.path, "/api/v1/Contact/5")
        XCTAssertEqual(script.requests[1].url?.query, "orderType=RE")
    }
}
