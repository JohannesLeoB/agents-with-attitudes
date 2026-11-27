import Foundation

public protocol TaskChangePort: Sendable {
    @discardableResult
    func apply(_ draft: ClickUpChangeDraft) async throws -> String
}
