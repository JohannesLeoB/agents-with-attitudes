import Assistant
import Core
import Foundation
import Hub
import Mail
import XCTest
@testable import Microsoft

private final class Locked<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value

    init(_ value: Value) {
        self.value = value
    }

    func with<R>(_ body: (inout Value) -> R) -> R {
        lock.lock()
        defer { lock.unlock() }
        return body(&value)
    }
}

private final class FakeHttp: HttpPort, @unchecked Sendable {
    typealias Responder = @Sendable (URLRequest) -> (Int, String)

    private let responder: Responder
    private let seen = Locked<[URLRequest]>([])

    init(_ responder: @escaping Responder = { _ in (200, "{}") }) {
        self.responder = responder
    }

    var requests: [URLRequest] { seen.with { $0 } }

    var bodies: [String] { requests.map { String(decoding: $0.httpBody ?? Data(), as: UTF8.self) } }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        seen.with { $0.append(request) }
        let (status, text) = responder(request)
        let response = HTTPURLResponse(url: request.url ?? URL(fileURLWithPath: "/"), statusCode: status, httpVersion: nil,
                                       headerFields: nil)
        return (Data(text.utf8), response ?? URLResponse())
    }

    func lines(for request: URLRequest) async throws -> (AsyncThrowingStream<String, any Error>, URLResponse) {
        throw URLError(.unsupportedURL)
    }
}

private final class FakeRedirect: RedirectPort, @unchecked Sendable {
    let stopped = Locked<Int>(0)
    let answer: @Sendable () -> URL

    init(answer: @escaping @Sendable () -> URL) {
        self.answer = answer
    }

    func start() async throws -> String { "http://localhost:9" }

    func awaitRedirect() async throws -> URL { answer() }

    func stop() {
        stopped.with { $0 += 1 }
    }
}

private let start = Date(timeIntervalSince1970: 1_000_000)

private func idToken(_ claims: [String: String]) -> String {
    let payload = try? JSONSerialization.data(withJSONObject: claims)
    return "e30." + URLSafeEngine.encodeURL(payload ?? Data()) + ".sig"
}

private func connector() -> Connector {
    Connector(id: "microsoft-1", provider: "microsoft", capabilities: [.mail], owner: .company, title: "offer.microsoft")
}

private func client(_ http: FakeHttp) -> OAuthClient {
    OAuthClient(registration: Registration(clientID: "client-id"), http: http)
}

private func query(_ url: URL) -> [String: String] {
    var result: [String: String] = [:]
    for item in URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? [] { result[item.name] = item.value }
    return result
}

final class MicrosoftTests: XCTestCase {
    private func signInClient(_ http: FakeHttp, browser: @escaping @Sendable (URL) async -> Bool,
                              redirect: @escaping @Sendable () -> any RedirectPort) -> SignInClient {
        SignInClient(oauth: client(http), openBrowser: browser, makeRedirect: redirect, clock: { start })
    }

    func testSignInRunsTheWholeFlowAndKeepsTheAddress() async throws {
        let token = idToken(["email": "me@outlook.com", "name": "Me"])
        let http = FakeHttp { _ in (200, #"{"access_token":"a","expires_in":3600,"refresh_token":"r","id_token":"\#(token)"}"#) }
        let opened = Locked<URL?>(nil)
        let redirect = FakeRedirect { URL(string: "http://localhost:9/?code=the-code&state=\(query(opened.with { $0 }!)["state"]!)")! }
        let signIn = signInClient(http, browser: { url in
            opened.with { $0 = url }
            return true
        }, redirect: { redirect })
        let grant = try await signIn.signIn(connector(), input: [Input.expectedAccountKey: "me@outlook.com"])
        XCTAssertEqual(query(try XCTUnwrap(opened.with { $0 }))["login_hint"], "me@outlook.com")
        XCTAssertEqual(grant.values[StoredToken.accessKey], "a")
        XCTAssertEqual(grant.values[StoredToken.refreshKey], "r")
        XCTAssertEqual(grant.values[StoredToken.addressKey], "me@outlook.com")
        XCTAssertEqual(grant.values[StoredToken.nameKey], "Me")
        XCTAssertTrue(try XCTUnwrap(http.bodies.first).contains("code=the-code"))
        XCTAssertGreaterThanOrEqual(redirect.stopped.with { $0 }, 1)
    }
}
