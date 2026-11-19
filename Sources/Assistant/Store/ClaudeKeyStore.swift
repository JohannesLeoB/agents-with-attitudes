import Core
import Foundation
import GRDB
import Hub
import Storage

public struct ClaudeKeyStore: KeyPort {
    private let credential: ClaudeCredential

    public init(credential: ClaudeCredential) {
        self.credential = credential
    }

    public func claudeKey() async -> ClaudeKey? {
        await credential.current()
    }
}
