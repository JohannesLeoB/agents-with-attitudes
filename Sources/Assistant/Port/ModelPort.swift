import Foundation
import Hub
import Observation

public protocol ModelPort: Sendable {
    func models(apiKey: String, fresh: Bool) async throws -> [ClaudeModel]
}
