import Foundation
import Synchronization

final class OfflineNetwork: URLProtocol {
    private static let asked = Mutex<[String]>([])

    static var requests: [String] { asked.withLock { $0 } }

    static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [OfflineNetwork.self]
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let line = (request.httpMethod ?? "") + " " + (request.url?.absoluteString ?? "")
        Self.asked.withLock { $0.append(line) }
        client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
    }

    override func stopLoading() {}
}
