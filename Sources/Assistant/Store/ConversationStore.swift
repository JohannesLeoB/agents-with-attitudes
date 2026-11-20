import Core
import Foundation
import Observation

@MainActor @Observable
public final class ConversationStore: MessagePort, ThreadPort, StepPort, ConversationCardsPort {
    static let fileExtension = "json"
    static let nameLength = 40
    static let idLength = 8

    public private(set) var conversations: [Conversation] = []
    public private(set) var unreadable = 0
    @ObservationIgnored private let place: @Sendable () -> URL
    @ObservationIgnored private var folder: URL
    @ObservationIgnored private var files: [UUID: URL] = [:]
    @ObservationIgnored private var loaded = false

    public init(folder: @escaping @Sendable () -> URL) {
        place = folder
        self.folder = folder()
    }

    public func load() {
        let now = place()
        guard !loaded || now != folder else { return }
        loaded = true
        folder = now
        files = [:]
        let decoder = Self.decoder
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        var found: [Conversation] = []
        var skipped = 0
        for url in urls where url.pathExtension == Self.fileExtension {
            do {
                let conversation = try decoder.decode(Conversation.self, from: Data(contentsOf: url))
                files[conversation.id] = url
                found.append(conversation)
            } catch {
                Log.failure("ConversationUnreadable", detail: url.lastPathComponent)
                skipped += 1
            }
        }
        unreadable = skipped
        conversations = found.sorted { $0.updated > $1.updated }
    }

    public func adopt(_ legacy: SQLiteMessageStore, area: String) {
        load()
        do {
            for key in try legacy.storedKeys() {
                let messages = try legacy.stored(key).map(ChatState.settled)
                if let first = messages.first {
                    var conversation = Conversation(title: Conversation.title(from: first.text), created: first.createdAt, area: area,
                                                    messages: messages)
                    conversation.updated = messages.last?.createdAt ?? first.createdAt
                    try start(conversation)
                }
                try legacy.clear(key: key)
            }
        } catch {
            Log.failure("ConversationUnadopted", detail: String(describing: error))
        }
    }

    private func index(_ scope: ConversationScope) -> Int? {
        guard let id = scope.thread else { return nil }
        return conversations.firstIndex { $0.id == id }
    }

    public func messages(for scope: ConversationScope) -> [Message] {
        index(scope).map { conversations[$0].messages } ?? []
    }

    public func loadIfNeeded(_ scope: ConversationScope) throws {
        load()
    }

    public func append(_ message: Message, to scope: ConversationScope) throws {
        guard let index = index(scope) else { throw CocoaError(.fileNoSuchFile) }
        conversations[index].messages.append(message)
        conversations[index].updated = message.createdAt
        try write(conversations[index])
        if index > 0 { conversations.insert(conversations.remove(at: index), at: 0) }
    }

    public func remove(_ ids: Set<UUID>, from scope: ConversationScope) throws {
        guard let index = index(scope) else { return }
        conversations[index].messages.removeAll { ids.contains($0.id) }
        try write(conversations[index])
    }

    public func clear(_ scope: ConversationScope) throws {
        guard let index = index(scope) else { return }
        conversations[index].messages = []
        try write(conversations[index])
    }

    public func attachmentPaths() throws -> Set<String> {
        load()
        var paths = Set<String>()
        for message in conversations.flatMap(\.messages) {
            for block in message.blocks {
                switch block {
                case .image(let ref), .document(let ref): paths.insert(ref.relativePath)
                case .proposal(let proposal): if case .formFill(let fill) = proposal.action { paths.insert(fill.file.relativePath) }
                default: break
                }
            }
        }
        return paths
    }

    public func updateStreamingText(id: UUID, text: String, in scope: ConversationScope) {
        guard let index = index(scope), let at = conversations[index].messages.firstIndex(where: { $0.id == id }) else { return }
        var blocks = conversations[index].messages[at].blocks
        if let textIndex = blocks.firstIndex(where: { if case .text = $0 { true } else { false } }) {
            blocks[textIndex] = .text(text)
        } else {
            blocks.insert(.text(text), at: 0)
        }
        conversations[index].messages[at].blocks = blocks
    }

    public func updateStreamingActivities(id: UUID, activities: [ContentBlock], in scope: ConversationScope) {
        guard let index = index(scope), let at = conversations[index].messages.firstIndex(where: { $0.id == id }) else { return }
        let text = conversations[index].messages[at].blocks.first { if case .text = $0 { true } else { false } } ?? .text("")
        conversations[index].messages[at].blocks = activities + [text]
    }

    public func updateAssistantTurn(id: UUID, blocks: [ContentBlock], status: TurnStatus, in scope: ConversationScope) throws {
        guard let index = index(scope), let at = conversations[index].messages.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].messages[at].blocks = blocks
        conversations[index].messages[at].status = status
        try write(conversations[index])
    }

    public func blocks(in conversation: UUID) -> [ContentBlock] {
        conversations.first { $0.id == conversation }?.messages.flatMap(\.blocks) ?? []
    }

    public func steps(for conversation: UUID) -> [Step] {
        conversations.first { $0.id == conversation }?.steps ?? []
    }

    public func setSteps(_ steps: [Step], for conversation: UUID) throws {
        try change(conversation) { $0.steps = steps }
    }

    public func start(_ conversation: Conversation) throws {
        load()
        try write(conversation)
        conversations.insert(conversation, at: 0)
    }

    public func change(_ id: UUID, _ edit: (inout Conversation) -> Void) throws {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        var changed = conversations[index]
        edit(&changed)
        try write(changed)
        conversations[index] = changed
    }

    public func discard(_ id: UUID) throws -> URL? {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return nil }
        var trashed: NSURL?
        if let url = files[id] {
            try FileManager.default.trashItem(at: url, resultingItemURL: &trashed)
        }
        conversations.remove(at: index)
        return trashed as URL?
    }

    public func restore(_ conversation: Conversation, from trashed: URL?) throws {
        let target = files[conversation.id] ?? url(for: conversation)
        if let trashed, FileManager.default.fileExists(atPath: trashed.path) {
            try FileManager.default.moveItem(at: trashed, to: target)
        } else {
            try write(conversation)
        }
        conversations.append(conversation)
        conversations.sort { $0.updated > $1.updated }
    }

    private func write(_ conversation: Conversation) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = files[conversation.id] ?? url(for: conversation)
        try Self.encoder.encode(conversation).write(to: url, options: .atomic)
        files[conversation.id] = url
    }

    private func url(for conversation: Conversation) -> URL {
        let day = conversation.created.formatted(.iso8601.year().month().day())
        let name = String(conversation.title.map { "/:\\".contains($0) ? "-" : $0 }.prefix(Self.nameLength))
            .trimmingCharacters(in: .whitespaces)
        let short = String(conversation.id.uuidString.prefix(Self.idLength)).lowercased()
        return folder.appendingPathComponent([day, name, short].filter { !$0.isEmpty }.joined(separator: " "), isDirectory: false)
            .appendingPathExtension(Self.fileExtension)
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
