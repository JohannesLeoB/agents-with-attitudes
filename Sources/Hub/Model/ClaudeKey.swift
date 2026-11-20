import Core
import Foundation

public struct ClaudeKey: Equatable, Sendable {
    public var apiKey: String
    public var model: String?

    public init(apiKey: String, model: String? = nil) {
        self.apiKey = apiKey
        self.model = model
    }
}
