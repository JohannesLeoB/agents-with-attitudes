import Foundation
import Hub

@MainActor
public protocol MailboxPort: AnyObject {
    var accounts: [Connector] { get }
    var events: AsyncStream<MailboxEvent> { get }
    var hasFiles: Bool { get }
    func folders(_ connector: Connector.ID) -> [Folder]
    func usesLabels(_ connector: Connector.ID) -> Bool
    func inboxOnly(_ connector: Connector.ID) -> Bool
    func sendLimit(_ connector: Connector.ID) async -> Int?
    func refreshFolders(_ connector: Connector.ID) async throws(HubFailure)
    func cached(_ connector: Connector.ID, folder: String) async -> [MessageSummary]
    func lastSync(_ connector: Connector.ID, folder: String) -> Date?
    func refresh(_ connector: Connector.ID, folder: String) async throws(HubFailure)
    func ranges(_ connector: Connector.ID) -> [MailboxRange]
    func rangeChanged(_ connector: Connector.ID) async
    func settleAttachments() async
    func moveAttachments(to folder: Data?, commit: @MainActor () throws -> Void) async -> Bool
    func canLoadOlder(_ connector: Connector.ID, folder: String) -> Bool
    func loadOlder(_ connector: Connector.ID, folder: String) async throws(HubFailure)
    func canSearchEverywhere(_ connector: Connector.ID) -> Bool
    func search(_ connector: Connector.ID, folder: String, query: String, scope: MailSearchScope,
                continuation: SearchContinuation?) async throws(HubFailure) -> SearchPage
    func searchLocal(_ connector: Connector.ID, query: String) -> [MessageSummary]
    func searchOpen(_ connector: Connector.ID, query: String, excluding folders: Set<String>) async -> [MessageSummary]
    func body(_ connector: Connector.ID, messageID: String) async throws(HubFailure) -> MessageBody
    func setFlags(_ connector: Connector.ID, messageID: String, add: Set<Flag>, remove: Set<Flag>) async throws(HubFailure)
    @discardableResult func archive(_ connector: Connector.ID, messageID: String) async throws(HubFailure) -> String?
    @discardableResult func move(_ connector: Connector.ID, messageID: String, toFolder: String) async throws(HubFailure) -> String?
    @discardableResult func untrash(_ connector: Connector.ID, messageID: String, toFolder: String) async throws(HubFailure) -> String?
    @discardableResult func trash(_ connector: Connector.ID, messageID: String) async throws(HubFailure) -> String?
    @discardableResult func markSpam(_ connector: Connector.ID, messageID: String, locates: Bool) async throws(HubFailure) -> String?
    func canPurge(_ connector: Connector.ID) -> Bool
    func offersSource(_ connector: Connector.ID) -> Bool
    func source(_ connector: Connector.ID, messageID: String) async throws(HubFailure) -> Data
    func checkPurge(_ connector: Connector.ID) async
    func purge(_ connector: Connector.ID, messageID: String) async throws(HubFailure)
    func attachment(_ connector: Connector.ID, messageID: String, attachmentID: String) async throws(HubFailure) -> Data
    func thread(_ connector: Connector.ID, messageID: String, threadID: String) async throws(HubFailure) -> [MessageSummary]
    func unreadCount(_ connector: Connector.ID) -> Int
    func progress(_ connector: Connector.ID, folder: String) -> SyncProgress?
    func draftIDs(_ connector: Connector.ID) -> Set<String>
    func sender(_ connector: Connector.ID) -> Participant
    func knownSenders(_ connector: Connector.ID) -> [Participant]
    func senders(_ connector: Connector.ID) async -> [Participant]
    func projectFolders() async throws(HubFailure) -> [ProjectFolder]
    func listFiles(_ connector: Connector.ID, folder: String) async throws(HubFailure) -> [FileEntry]
    func readFile(_ connector: Connector.ID, fileID: String) async throws(HubFailure) -> Data
    func putFile(_ connector: Connector.ID, folder: String, name: String, mimeType: String, data: Data) async throws(HubFailure) -> FileEntry
}

@MainActor
public protocol OutboxPort: AnyObject {
    var outbox: [OutboxItem] { get }
    var unsavedCount: Int { get }
    var keptDrafts: [KeptDraft] { get }
    func keep(_ kept: KeptDraft)
    func dropKept(_ id: UUID)
    func resave()
    func saveDraft(_ connector: Connector.ID, _ draft: Draft, replacing previous: SavedDraft?) async throws(HubFailure) -> SavedDraft
    func loadDraft(_ connector: Connector.ID, messageID: String) async throws(HubFailure) -> StoredDraft
    func deleteDraft(_ connector: Connector.ID, draftID: String) async throws(HubFailure)
    func abandonDraft(_ connector: Connector.ID, draftID: String) async
    func retryPendingDeletes() async
    func send(_ connector: Connector.ID, _ draft: Draft) async -> SendOutcome
    func sendDraft(_ connector: Connector.ID, draftID: String, mirrorID: String?, _ draft: Draft) async -> SendOutcome
    func resend(_ id: OutboxItem.ID, _ draft: Draft, draftID: String?) async -> SendOutcome?
    func confirm(_ id: OutboxItem.ID) async
    @discardableResult func discard(_ id: OutboxItem.ID) -> Bool
    func revise(_ id: OutboxItem.ID, _ draft: Draft)
    func plan(_ connector: Connector.ID, _ draft: Draft, draftID: String?, mirrorID: String?, at date: Date) -> OutboxItem.ID
    func sendNow(_ id: OutboxItem.ID) async -> SendOutcome?
    func unplan(_ id: OutboxItem.ID) -> OutboxItem?
}
