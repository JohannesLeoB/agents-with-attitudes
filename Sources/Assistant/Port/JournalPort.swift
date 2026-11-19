import Foundation

public protocol JournalPort: Sendable {
    @discardableResult
    func append(_ entry: JournalEntry) async throws -> JournalEntry
}
