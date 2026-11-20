import Foundation
import Hub
import Mail

@MainActor
final class SampleOutbox: OutboxPort {
    private(set) var outbox: [OutboxItem]
    let unsavedCount: Int
    private let failures: [String: Hint]

    init(_ sample: WorldSample.Mail) {
        unsavedCount = sample.unsaved
        failures = Dictionary(sample.compose.compactMap { entry in entry.failure.map { (entry.subject, $0) } }, uniquingKeysWith: { first, _ in first })
        outbox = sample.outbox.map { queued in
            OutboxItem(id: UUID(), connector: queued.connector, draft: Draft(to: queued.to, subject: queued.subject, body: ""),
                       messageID: UUID().uuidString.lowercased(), draftID: nil, state: Self.state(queued), attempts: 1)
        }
    }

    private static func state(_ queued: WorldSample.Queued) -> OutboxState {
        let hint = queued.hint ?? Hint(text: "hub.hint.provider.transient")
        switch queued.state {
        case "failed": return .failed(hint)
        case "unverified": return .unverified(hint)
        case "planned": return .planned(queued.at ?? .distantFuture)
        case "missed": return .missed(queued.at ?? .distantPast)
        case "sending": return .sending
        default: return .waiting
        }
    }

    var keptDrafts: [KeptDraft] { [] }

    func keep(_ kept: KeptDraft) {}

    func dropKept(_ id: UUID) {}

    func resave() {}

    func saveDraft(_ connector: Connector.ID, _ draft: Draft, replacing previous: SavedDraft?) async throws(HubFailure) -> SavedDraft {
        if let failure = failures[draft.subject] { throw .provider(failure) }
        return SavedDraft(id: previous?.id ?? UUID().uuidString)
    }

    func loadDraft(_ connector: Connector.ID, messageID: String) async throws(HubFailure) -> StoredDraft { throw .notConnected(connector) }

    func deleteDraft(_ connector: Connector.ID, draftID: String) async throws(HubFailure) {}

    func abandonDraft(_ connector: Connector.ID, draftID: String) async {}

    func retryPendingDeletes() async {}

    func send(_ connector: Connector.ID, _ draft: Draft) async -> SendOutcome { .sent }

    func sendDraft(_ connector: Connector.ID, draftID: String, mirrorID: String?, _ draft: Draft) async -> SendOutcome { .sent }

    func resend(_ id: OutboxItem.ID, _ draft: Draft, draftID: String?) async -> SendOutcome? { nil }

    func confirm(_ id: OutboxItem.ID) async {}

    func discard(_ id: OutboxItem.ID) -> Bool { false }

    func revise(_ id: OutboxItem.ID, _ draft: Draft) {}

    func plan(_ connector: Connector.ID, _ draft: Draft, draftID: String?, mirrorID: String?, at date: Date) -> OutboxItem.ID { UUID() }

    func sendNow(_ id: OutboxItem.ID) async -> SendOutcome? { nil }

    func unplan(_ id: OutboxItem.ID) -> OutboxItem? { nil }
}
