import Core
import Foundation
import Hub
import Storage

public protocol KeyPort: Sendable {
    func claudeKey() async -> ClaudeKey?
}
