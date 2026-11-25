import Foundation
import Observation

public protocol ModelPort: Sendable {
    func models(apiKey: String, fresh: Bool) async throws -> [ClaudeModel]
}
