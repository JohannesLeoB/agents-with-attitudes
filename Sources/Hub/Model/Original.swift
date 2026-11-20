import Core
import Foundation

public struct Original: Equatable, Codable, Sendable {
    public var provider: String
    public var status: Int?
    public var code: String?
    public var text: String?
    public var extra: [String: String]

    public init(provider: String, status: Int? = nil, code: String? = nil, text: String? = nil,
                extra: [String: String] = [:]) {
        self.provider = provider
        self.status = status
        self.code = code
        self.text = text
        self.extra = extra
    }
}
