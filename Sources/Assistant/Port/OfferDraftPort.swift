import Foundation

public protocol OfferDraftPort: Sendable {
    func save(_ draft: OfferDraft) async throws -> String
}
