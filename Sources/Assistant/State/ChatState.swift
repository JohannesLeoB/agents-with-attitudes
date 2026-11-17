import Core
import Foundation
import Hub
import Observation

@MainActor @Observable
public final class ChatState {
    public enum Note: Equatable, Sendable {
        case deleted(String)
        case rejected(AttachmentFailure)
        case privacyUnreadable
    }

    public struct Pending: Identifiable, Equatable, Sendable {
        public let id: UUID
        public let file: AttachmentRef
    }

    public var draft = ""
    public var query = ""
    public private(set) var currentID: UUID?
    public private(set) var audience = ConversationAudience.general
    public private(set) var pending: [Pending] = []
    public private(set) var busy = false
    public private(set) var note: Note?
    public private(set) var noteSerial = 0
    public private(set) var availableCategories: Set<PrivacyCategory> = []
    @ObservationIgnored private var deleted: (conversation: Conversation, trashed: URL?)?
    @ObservationIgnored private var resumed = false
    @ObservationIgnored private var running: ConversationScope?
    public let usage: UsageState?
    @ObservationIgnored private let stock: (any StockActPort)?
    @ObservationIgnored private let packs: (any PackPort)?
    public let models: ModelChoiceState?
    @ObservationIgnored private let chat: any ChatPort
    @ObservationIgnored private let threads: (any ThreadPort)?
    @ObservationIgnored private let engine: ConversationEngine
    @ObservationIgnored private let attachments: any AttachmentPort
    @ObservationIgnored private let privacy: any PrivacyPort

    public init(chat: any ChatPort, engine: ConversationEngine, attachments: any AttachmentPort, privacy: any PrivacyPort,
                usage: UsageState? = nil, stock: (any StockActPort)? = nil, models: ModelChoiceState? = nil,
                packs: (any PackPort)? = nil, threads: (any ThreadPort)? = nil) {
        self.usage = usage
        self.stock = stock
        self.packs = packs
        self.models = models
        self.chat = chat
        self.threads = threads
        self.engine = engine
        self.attachments = attachments
        self.privacy = privacy
        engine.observeCategories { [weak self] categories in self?.availableCategories = categories }
    }

    private var scope: ConversationScope {
        guard let currentID else { return threads == nil ? .home : .thread(UUID()) }
        return .thread(currentID)
    }

    public var turns: [ChatTurn] {
        ThreadEngine.turns(chat.messages(for: scope))
    }

    public var conversations: [Conversation] {
        threads?.conversations ?? []
    }

    public var current: Conversation? {
        guard let currentID else { return nil }
        return conversations.first { $0.id == currentID }
    }

    public var found: [Conversation] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return conversations }
        return conversations.filter { $0.searchable.contains(needle) }
    }

    public var canSend: Bool {
        busy == false && (draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false || pending.isEmpty == false)
    }

    public func load() {
        threads?.load()
        do {
            try chat.loadIfNeeded(scope)
        } catch {
            Log.failure("ChatUnloaded", detail: String(describing: error))
        }
        guard !resumed else { return }
        resumed = true
        if currentID == nil, let first = conversations.first { open(first.id) }
    }

    public func open(_ id: UUID) {
        guard let conversation = conversations.first(where: { $0.id == id }) else { return }
        currentID = id
        audience = conversation.audience
    }

    public func startNew(for audience: ConversationAudience? = nil) {
        if let audience { self.audience = audience }
        currentID = nil
    }

    public func pin(_ id: UUID) {
        do {
            try threads?.change(id) { $0.pinned.toggle() }
        } catch {
            Log.failure("ConversationUnsaved", detail: String(describing: error))
        }
    }

    public func delete(_ id: UUID) {
        guard let threads, let conversation = conversations.first(where: { $0.id == id }) else { return }
        do {
            let trashed = try threads.discard(id)
            deleted = (conversation, trashed)
            if running == .thread(id) { engine.cancel() }
            if currentID == id { currentID = nil }
            show(.deleted(conversation.title))
        } catch {
            Log.failure("ConversationUndeleted", detail: String(describing: error))
        }
    }

    public func undo() {
        guard case .deleted = note, let deleted, let threads else { return }
        note = nil
        do {
            try threads.restore(deleted.conversation, from: deleted.trashed)
            open(deleted.conversation.id)
        } catch {
            Log.failure("ConversationUnrestored", detail: String(describing: error))
        }
        self.deleted = nil
    }

    public func attach(_ urls: [URL]) async {
        for url in urls {
            do {
                let file = try await attachments.save(url)
                pending.append(Pending(id: UUID(), file: file))
            } catch let failure as AttachmentFailure {
                show(.rejected(failure))
            } catch {
                show(.rejected(.unreadable(url.lastPathComponent)))
            }
        }
    }

    public func removePending(_ id: Pending.ID) {
        pending.removeAll { $0.id == id }
        sweep()
    }

    public func send(choices: PrivacyChoices, profile: UserProfile? = nil, brief: AreaBrief? = nil, area: String = "") async -> Bool {
        guard canSend else { return false }
        closeUndo()
        let text = draft
        let files = choices.chatFiles ? pending.map(\.file) : []
        draft = ""
        pending = []
        if choices.chatFiles == false { sweep() }
        guard text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false || files.isEmpty == false else { return false }
        guard begin(text.isEmpty ? files.first?.fileName ?? "" : text, area: area) else { return false }
        return await run(text, files: files, choices: choices, profile: profile, brief: brief)
    }

    public func ask(_ text: String, choices: PrivacyChoices, profile: UserProfile? = nil, brief: AreaBrief? = nil, area: String = "") async -> Bool {
        guard busy == false, text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else { return false }
        closeUndo()
        guard begin(text, area: area) else { return false }
        return await run(text, files: [], choices: choices, profile: profile, brief: brief)
    }

    private func begin(_ question: String, area: String) -> Bool {
        guard currentID == nil, let threads else { return true }
        let conversation = Conversation(title: Conversation.title(from: question), area: area, audience: audience)
        do {
            try threads.start(conversation)
            currentID = conversation.id
            return true
        } catch {
            Log.failure("ConversationUnsaved", detail: String(describing: error))
            return false
        }
    }

    public func retry(choices: PrivacyChoices, profile: UserProfile? = nil, brief: AreaBrief? = nil) async -> Bool {
        load()
        let messages = chat.messages(for: scope)
        guard busy == false,
              let index = messages.lastIndex(where: { if case .failed = $0.status { true } else { false } }),
              index > 0, messages[index - 1].role == .user else { return false }
        let question = messages[index - 1]
        do {
            try chat.remove([question.id, messages[index].id], from: scope)
        } catch {
            return false
        }
        return await run(question.text, files: ThreadEngine.attachments(question), choices: choices, profile: profile, brief: brief)
    }

    public func confirm(_ change: StockChange) async {
        guard change.state == .pending, let stock else { return }
        var settled = change
        switch await stock.perform(change) {
        case .done(let text):
            settled.state = .done
            settled.outcome = text
        case .failed(let text):
            settled.state = .failed
            settled.outcome = text
        }
        replace(settled)
    }

    public func cancel(_ change: StockChange) {
        guard change.state == .pending else { return }
        var settled = change
        settled.state = .cancelled
        replace(settled)
    }

    public func revise(_ change: StockChange) {
        cancel(change)
        draft = "\(change.title) \u{2013} bitte so ändern: "
    }

    private func replace(_ change: StockChange) {
        for message in chat.messages(for: scope) {
            guard message.blocks.contains(where: { if case .stockChange(let held) = $0 { held.id == change.id } else { false } }) else { continue }
            let blocks = message.blocks.map { block -> ContentBlock in
                if case .stockChange(let held) = block, held.id == change.id { return .stockChange(change) }
                return block
            }
            do {
                try chat.updateAssistantTurn(id: message.id, blocks: blocks, status: message.status, in: scope)
            } catch {
                Log.failure("ChatUnsaved", detail: String(describing: error))
            }
            return
        }
    }

    public func stop() {
        engine.cancel()
    }

    public func dismiss() {
        let closing = deleted != nil && note.map { if case .deleted = $0 { true } else { false } } == true
        if closing { deleted = nil }
        note = nil
        if closing { sweep() }
    }

    private func closeUndo() {
        if case .deleted = note { dismiss() }
    }

    private func show(_ next: Note) {
        if case .deleted = next {} else { closeUndo() }
        note = next
        noteSerial += 1
    }

    private func sweep() {
        guard let stored = try? chat.attachmentPaths() else { return }
        let held = (deleted?.conversation.messages ?? []).flatMap(ThreadEngine.attachments) + pending.map(\.file)
        attachments.sweep(keeping: stored.union(held.map(\.relativePath)))
    }

    private func run(_ text: String, files: [AttachmentRef], choices: PrivacyChoices, profile: UserProfile?,
                     brief: AreaBrief?) async -> Bool {
        load()
        let scope = scope
        busy = true
        running = scope
        let reading = privacy.current()
        if reading.readable == false { show(.privacyUnreadable) }
        var knowledge: ActiveKnowledge?
        if choices.assistantOff == false, reading.settings.shares(.catalogCalculation) { knowledge = await packs?.knowledge() }
        let context = ConversationContext(focusedProjectID: audience.projectNumber, profile: profile, knowledge: knowledge, brief: brief)
        await engine.send(text, scope: scope, context: context,
                          privacy: PrivacySnapshot(choices: choices, settings: reading.settings), attachments: files)
        busy = false
        running = nil
        guard let last = chat.messages(for: scope).last else { return false }
        return last.role == .assistant && last.status == .complete
    }

    static func settled(_ message: Message) -> Message {
        guard message.status == .streaming else { return message }
        var copy = message
        copy.id = UUID()
        copy.status = .failed("")
        return copy
    }
}
