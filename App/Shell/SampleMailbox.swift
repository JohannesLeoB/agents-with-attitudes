import Foundation
import Hub
import Mail

@MainActor
final class SampleMailbox: MailboxPort {
    let accounts: [Connector]
    let events: AsyncStream<MailboxEvent>
    private let sample: WorldSample.Mail
    private let folderList: [Folder]
    private let shown: [MessageSummary]
    private let all: [MessageSummary]
    private let owner: String
    private let unread: [String: Int]

    init(_ sample: WorldSample.Mail, profile: String) {
        self.sample = sample
        events = AsyncStream { _ in }
        accounts = sample.accounts.map { account in
            Connector(id: account.id, provider: account.provider, capabilities: [.mail], owner: .person(Assembly.localPerson.id), title: account.title,
                  account: account.account, state: WorldSample.state(account.state, hint: account.hint))
        }
        unread = Dictionary(sample.accounts.map { ($0.id, $0.unread) }, uniquingKeysWith: { first, _ in first })
        owner = profile
        folderList = sample.folders.map { Folder(id: $0.id, name: $0.name, role: FolderRole(rawValue: $0.role) ?? .other) } + Self.labels(sample.labelFill)
        let listed = sample.messages.filter { $0.hidden != true }.map(\.summary)
        let extra = Self.filled(sample.fill, from: sample.messages)
        shown = listed + extra
        all = sample.messages.map(\.summary) + extra
    }

    private static func labels(_ fill: WorldSample.LabelFill?) -> [Folder] {
        guard let fill, !fill.patterns.isEmpty else { return [] }
        return (0..<fill.count).map { index in
            let pattern = fill.patterns[index % fill.patterns.count]
            let path = pattern.replacingOccurrences(of: "{n}", with: String(index / fill.patterns.count + 1))
            return Folder(id: path + "#" + String(index), name: path.components(separatedBy: "/").last ?? path, role: .other)
        }
    }

    private static func filled(_ fill: WorldSample.Fill?, from messages: [WorldSample.Message]) -> [MessageSummary] {
        guard let fill else { return [] }
        let templates = fill.from.compactMap { id in messages.first { $0.id == id }?.summary }
        guard !templates.isEmpty else { return [] }
        let start = messages.compactMap(\.receivedAt).min() ?? .distantPast
        return (0..<fill.count).map { index in
            var copy = templates[index % templates.count]
            copy.id += "-" + String(index)
            copy.receivedAt = start.addingTimeInterval(-Double((index + 1) * fill.seconds))
            return copy
        }
    }

    private var selectedFolder: String {
        sample.folder ?? folderList.first { $0.role == .inbox }?.id ?? ""
    }

    var hasFiles: Bool { false }

    func folders(_ connector: Connector.ID) -> [Folder] { folderList }

    func usesLabels(_ connector: Connector.ID) -> Bool { sample.labels }

    func inboxOnly(_ connector: Connector.ID) -> Bool { false }

    func sendLimit(_ connector: Connector.ID) async -> Int? { nil }

    func refreshFolders(_ connector: Connector.ID) async throws(HubFailure) {}

    func cached(_ connector: Connector.ID, folder: String) async -> [MessageSummary] {
        connector == sample.selected && folder == selectedFolder ? shown : []
    }

    func lastSync(_ connector: Connector.ID, folder: String) -> Date? { sample.lastSync }

    func refresh(_ connector: Connector.ID, folder: String) async throws(HubFailure) {
        if let failure = sample.failure, connector == sample.selected { throw .provider(failure) }
    }

    func ranges(_ connector: Connector.ID) -> [MailboxRange] { [] }

    func rangeChanged(_ connector: Connector.ID) async {}

    func settleAttachments() async {}

    func moveAttachments(to folder: Data?, commit: @MainActor () throws -> Void) async -> Bool { false }

    func canLoadOlder(_ connector: Connector.ID, folder: String) -> Bool { false }

    func loadOlder(_ connector: Connector.ID, folder: String) async throws(HubFailure) {}

    func canSearchEverywhere(_ connector: Connector.ID) -> Bool { false }

    func search(_ connector: Connector.ID, folder: String, query: String, scope: MailSearchScope,
                continuation: SearchContinuation?) async throws(HubFailure) -> SearchPage {
        throw .notConnected(connector)
    }

    func searchLocal(_ connector: Connector.ID, query: String) -> [MessageSummary] { [] }

    func searchOpen(_ connector: Connector.ID, query: String, excluding folders: Set<String>) async -> [MessageSummary] { [] }

    func body(_ connector: Connector.ID, messageID: String) async throws(HubFailure) -> MessageBody {
        let entry = sample.messages.first { $0.id == messageID } ?? sample.messages.first { messageID.hasPrefix($0.id + "-") }
        let files = (entry?.attachments ?? []).map { AttachmentInfo(id: $0.id, filename: $0.filename, mimeType: $0.mimeType, sizeBytes: $0.sizeBytes) }
        guard let body = entry?.body else { return MessageBody(text: entry?.snippet ?? "", attachments: files) }
        return MessageBody(text: body.text, html: body.html, attachments: files, unsubscribe: body.unsubscribe)
    }

    func setFlags(_ connector: Connector.ID, messageID: String, add: Set<Flag>, remove: Set<Flag>) async throws(HubFailure) {}

    func archive(_ connector: Connector.ID, messageID: String) async throws(HubFailure) -> String? { nil }

    func move(_ connector: Connector.ID, messageID: String, toFolder: String) async throws(HubFailure) -> String? { nil }

    func untrash(_ connector: Connector.ID, messageID: String, toFolder: String) async throws(HubFailure) -> String? { nil }

    func trash(_ connector: Connector.ID, messageID: String) async throws(HubFailure) -> String? { nil }

    func markSpam(_ connector: Connector.ID, messageID: String, locates: Bool) async throws(HubFailure) -> String? { nil }

    func canPurge(_ connector: Connector.ID) -> Bool { false }

    func offersSource(_ connector: Connector.ID) -> Bool { false }

    func source(_ connector: Connector.ID, messageID: String) async throws(HubFailure) -> Data { throw .notConnected(connector) }

    func checkPurge(_ connector: Connector.ID) async {}

    func purge(_ connector: Connector.ID, messageID: String) async throws(HubFailure) { throw .notConnected(connector) }

    func attachment(_ connector: Connector.ID, messageID: String, attachmentID: String) async throws(HubFailure) -> Data { throw .notConnected(connector) }

    func thread(_ connector: Connector.ID, messageID: String, threadID: String) async throws(HubFailure) -> [MessageSummary] {
        guard !threadID.isEmpty else { return all.filter { $0.id == messageID } }
        return all.filter { $0.threadID == threadID }
    }

    func unreadCount(_ connector: Connector.ID) -> Int { unread[connector] ?? 0 }

    func progress(_ connector: Connector.ID, folder: String) -> SyncProgress? {
        guard let pair = sample.progress, let done = pair.first, let total = pair.last else { return nil }
        return SyncProgress(done: done, total: total)
    }

    func draftIDs(_ connector: Connector.ID) -> Set<String> {
        connector == sample.selected ? Set((0..<sample.drafts).map { "draft-" + String($0) }) : []
    }

    func sender(_ connector: Connector.ID) -> Participant {
        Participant(name: owner, address: accounts.first { $0.id == connector }?.account ?? "")
    }

    func knownSenders(_ connector: Connector.ID) -> [Participant] { [sender(connector)] }

    func senders(_ connector: Connector.ID) async -> [Participant] { knownSenders(connector) }

    func projectFolders() async throws(HubFailure) -> [ProjectFolder] { [] }

    func listFiles(_ connector: Connector.ID, folder: String) async throws(HubFailure) -> [FileEntry] { [] }

    func readFile(_ connector: Connector.ID, fileID: String) async throws(HubFailure) -> Data { throw .notConnected(connector) }

    func putFile(_ connector: Connector.ID, folder: String, name: String, mimeType: String, data: Data) async throws(HubFailure) -> FileEntry {
        throw .notConnected(connector)
    }
}
