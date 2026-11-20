import Assistant
import Core
import Foundation
import Hub
import XCTest
@testable import Shipping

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
        throw ShippingFailure.transport("lines")
    }
}

final class ShippingTests: XCTestCase {
    func testTrackingRequestAndMapping() async throws {
        let http = FakeHttp([(200, #"{"shipments":[{"status":{"statusCode":"transit","status":"unterwegs"},"estimatedTimeOfDelivery":"morgen"}]}"#)])
        let tracked = try await TrackingClient(apiKey: "k", http: http).track(
            Shipment(trackingNumber: "JJD1", carrier: .dhl, label: "L", projectNumber: "P"))
        XCTAssertEqual(tracked.status, .inTransit)
        XCTAssertEqual(tracked.statusText, "morgen")
        XCTAssertEqual(tracked.label, "L")
        XCTAssertEqual(tracked.projectNumber, "P")
        let request = http.script.requests[0]
        XCTAssertEqual(request.value(forHTTPHeaderField: "DHL-API-Key"), "k")
        XCTAssertEqual(request.url?.absoluteString, "https://api-eu.dhl.com/track/shipments?trackingNumber=JJD1&language=de")
    }
}
