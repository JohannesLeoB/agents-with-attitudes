import Foundation

public protocol ContactSavePort: Sendable {
    func save(_ contact: ContactDraft) async throws
}
