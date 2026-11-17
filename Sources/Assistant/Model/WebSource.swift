import Foundation

public struct WebSource: Codable, Sendable, Equatable {
    public let url: String
    public let title: String

    init(url: String, title: String) {
        self.url = url
        self.title = title
    }

    public var host: String { Self.host(of: url) }

    static func host(of url: String) -> String {
        guard let host = URL(string: url)?.host(), host.isEmpty == false else { return url }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}

struct WebStep: Sendable, Equatable {
    enum Kind: Sendable, Equatable {
        case search
        case fetch
    }

    let kind: Kind
    let detail: String
    let failed: Bool
    var seconds: Double?
}
