import Core
import Foundation
import Hub
import Observation

@MainActor @Observable
public final class ChatState {
    public enum Toast: Equatable, Sendable {
        case deleted(String)
        case rejected(AttachmentFailure)
        case privacyUnreadable
        case unsaved
    }

    public enum Drop: Sendable, Equatable {
        case file(URL)
        case link(URL)
        case data(Attachment)
    }

    public struct Pending: Identifiable, Equatable, Sendable {
        public let id: UUID
        public let file: AttachmentRef
    }

    public var draft = ""
    public var query = ""
    public private(set) var currentID: UUID?
    public private(set) var mentions: [Mention] = []
    private var hits: (query: String, mentions: [Mention])?
    public var preview: AnswerFile?
    @ObservationIgnored public var located: ((AnswerFile) -> Void)?
    public var areas: [String] = []
    public private(set) var pending: [Pending] = []
    public private(set) var busy = false
    public private(set) var answeredHere = 0
    public private(set) var note: Toast?
    public private(set) var noteSerial = 0
    public private(set) var availableCategories: Set<PrivacyCategory> = []
    @ObservationIgnored private var deleted: (conversation: Conversation, trashed: URL?)?
    @ObservationIgnored private var resumed = false
    private var running: ConversationScope?
    @ObservationIgnored private var performing: Set<UUID> = []
    @ObservationIgnored private let stock: (any StockActPort)?
    @ObservationIgnored private let proposals: (any ProposalPort)?
    @ObservationIgnored private let packs: (any PackPort)?
    @ObservationIgnored private let messages: any MessagePort
    @ObservationIgnored private let threads: any ThreadPort
    @ObservationIgnored private let engine: ConversationEngine
    @ObservationIgnored private let attachments: any AttachmentPort
    @ObservationIgnored private let privacy: any PrivacyPort
    @ObservationIgnored private let actor: String

    public init(messages: any MessagePort, threads: any ThreadPort, engine: ConversationEngine, attachments: any AttachmentPort,
                privacy: any PrivacyPort, actor: String, stock: (any StockActPort)? = nil, packs: (any PackPort)? = nil,
                proposals: (any ProposalPort)? = nil) {
        self.actor = actor
        self.stock = stock
        self.proposals = proposals
        self.packs = packs
        self.messages = messages
        self.threads = threads
        self.engine = engine
        self.attachments = attachments
        self.privacy = privacy
        engine.observeCategories { [weak self] categories in self?.availableCategories = categories }
    }

    private var scope: ConversationScope? {
        currentID.map(ConversationScope.thread)
    }

    public var turns: [ConversationTurn] {
        scope.map { ThreadEngine.turns(messages.messages(for: $0)) } ?? []
    }

    public var conversations: [Conversation] {
        threads.conversations
    }

    public var unreadableConversations: Int { threads.unreadable }

    public var current: Conversation? {
        guard let currentID else { return nil }
        return conversations.first { $0.id == currentID }
    }

    public var found: [Conversation] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return conversations }
        return conversations.filter { $0.searchable.contains(needle) }
    }

    private var answering: Bool { running != nil && running == scope }

    public var runningLabel: String? {
        guard answering else { return nil }
        return Self.running(in: turns.last)
    }

    private static func running(in turn: ConversationTurn?) -> String? {
        for case .running(let label) in (turn?.blocks ?? []).reversed() { return label }
        return nil
    }

    public var phase: ConversationPhase {
        let last = turns.last
        if answering {
            guard let last, last.kind == .streaming else { return .thinking(nil) }
            if let label = Self.running(in: last) { return .thinking(label) }
            if case .text = last.blocks.last { return .answering }
            return .thinking(nil)
        }
        if last?.kind == .failed { return .failed }
        if draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false { return .listening }
        return .ready
    }

    public var touched: [Mention] {
        Mention.merged(mentions, current?.mentions ?? [])
    }

    public var mentioning: String? {
        guard let at = draft.lastIndex(of: "@") else { return nil }
        let before = draft[..<at].last
        let word = draft[draft.index(after: at)...]
        guard before == nil || before?.isWhitespace == true, !word.contains(where: \.isNewline) else { return nil }
        return String(word)
    }

    public var suggestions: [Mention] {
        guard let hits, hits.query == mentioning else { return [] }
        return hits.mentions
    }

    public func suggest(_ mentions: [Mention], for query: String) {
        hits = (query, mentions)
    }

    public func mention(_ mention: Mention) {
        if let query = mentioning { draft.removeLast(query.count + 1) }
        hits = nil
        guard !mentions.contains(where: { $0.id == mention.id }) else { return }
        mentions.append(mention)
    }

    public func unmention(_ id: Mention.ID) {
        mentions.removeAll { $0.id == id }
    }

    public func offer(_ mention: Mention?) {
        guard let mention, mentions.isEmpty, !(current?.mentions.contains(mention) ?? false) else { return }
        mentions = [mention]
    }

    public var canSend: Bool {
        busy == false && (draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false || pending.isEmpty == false)
    }

    public func load() {
        threads.load()
        if let currentID, !conversations.contains(where: { $0.id == currentID }) {
            startNew()
            resumed = false
        }
        if let scope {
            do {
                try messages.loadIfNeeded(scope)
            } catch {
                Log.failure("ConversationUnloaded", detail: String(describing: error))
            }
        }
        guard !resumed else { return }
        resumed = true
        if currentID == nil, let first = conversations.first { open(first.id) }
    }

    public func open(_ id: UUID) {
        guard conversations.contains(where: { $0.id == id }) else { return }
        currentID = id
        mentions = []
        preview = nil
    }

    public func startNew() {
        currentID = nil
        mentions = []
        preview = nil
    }

    public func pin(_ id: UUID) {
        do {
            try threads.change(id) { $0.pinned.toggle() }
        } catch {
            Log.failure("ConversationUnsaved", detail: String(describing: error))
            show(.unsaved)
        }
    }

    public func delete(_ id: UUID) {
        guard let conversation = conversations.first(where: { $0.id == id }) else { return }
        do {
            let trashed = try threads.discard(id)
            deleted = (conversation, trashed)
            if running == .thread(id) { engine.cancel() }
            if currentID == id { startNew() }
            show(.deleted(conversation.title))
        } catch {
            Log.failure("ConversationUndeleted", detail: String(describing: error))
            show(.unsaved)
        }
    }

    public func undo() {
        guard case .deleted = note, let deleted else { return }
        note = nil
        do {
            try threads.restore(deleted.conversation, from: deleted.trashed)
            open(deleted.conversation.id)
            self.deleted = nil
        } catch {
            Log.failure("ConversationUnrestored", detail: String(describing: error))
            show(.unsaved)
        }
    }

    public func unsaved() {
        show(.unsaved)
    }

    public func unopened(_ name: String) {
        show(.rejected(.unreadable(name)))
    }

    public func attach(_ urls: [URL]) async {
        await attach(urls.map(Drop.file))
    }

    public func attach(_ drops: [Drop]) async {
        for drop in drops {
            do {
                let file = switch drop {
                case .file(let url): try await attachments.save(url)
                case .link(let url):
                    try attachments.save(Attachment(filename: url.absoluteString, mimeType: AttachmentKind.linkType,
                                                    data: Data(url.absoluteString.utf8)))
                case .data(let attachment): try attachments.save(attachment)
                }
                pending.append(Pending(id: UUID(), file: file))
            } catch let failure as AttachmentFailure {
                show(.rejected(failure))
            } catch {
                show(.rejected(.unreadable(Self.name(of: drop))))
            }
        }
    }

    static func name(of drop: Drop) -> String {
        switch drop {
        case .file(let url): url.lastPathComponent
        case .link(let url): url.absoluteString
        case .data(let attachment): attachment.filename
        }
    }

    public func removePending(_ id: Pending.ID) {
        let dropped = pending.filter { $0.id == id }.map(\.file.relativePath)
        pending.removeAll { $0.id == id }
        sweep(Set(dropped))
    }

    public func send(choices: PrivacyChoices, profile: UserProfile? = nil, brief: AreaBrief? = nil, area: String = "") async -> Bool {
        guard canSend else { return false }
        closeUndo()
        let text = draft
        let held = choices.chatFiles ? pending : []
        let files = held.map(\.file)
        let dropped = choices.chatFiles ? [] : pending.map(\.file.relativePath)
        draft = ""
        pending = []
        sweep(Set(dropped))
        guard text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false || files.isEmpty == false else { return false }
        guard begin(text.isEmpty ? files.first?.fileName ?? "" : text, area: area,
                    files: files.map { Mention(kind: .file, key: $0.relativePath, name: $0.fileName) }) else {
            if draft.isEmpty { draft = text }
            pending = held + pending
            show(.unsaved)
            return false
        }
        let asked = scope
        let outcome = await run(text, files: files, choices: choices, profile: profile, brief: brief)
        if outcome == nil, scope == asked { pending = held + pending }
        return outcome ?? false
    }

    public func ask(_ text: String, choices: PrivacyChoices, profile: UserProfile? = nil, brief: AreaBrief? = nil, area: String = "") async -> Bool {
        guard busy == false, text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else { return false }
        closeUndo()
        guard begin(text, area: area) else {
            show(.unsaved)
            return false
        }
        return await run(text, files: [], choices: choices, profile: profile, brief: brief) ?? false
    }

    private func begin(_ question: String, area: String, files: [Mention] = []) -> Bool {
        let touched = Mention.merged(mentions, files)
        do {
            if let currentID {
                try threads.change(currentID) { $0.mentions = Mention.merged($0.mentions, touched) }
            } else {
                let conversation = Conversation(title: Conversation.title(from: question), area: area, mentions: touched)
                try threads.start(conversation)
                currentID = conversation.id
            }
            mentions = []
            return true
        } catch {
            Log.failure("ConversationUnsaved", detail: String(describing: error))
            return false
        }
    }

    public func retry(choices: PrivacyChoices, profile: UserProfile? = nil, brief: AreaBrief? = nil) async -> Bool {
        await rerun(choices: choices, profile: profile, brief: brief) { messages in
            messages.lastIndex { if case .failed = $0.status { true } else { false } }
        }
    }

    public func rephrase(choices: PrivacyChoices, profile: UserProfile? = nil, brief: AreaBrief? = nil) async -> Bool {
        await rerun(choices: choices, profile: profile, brief: brief) { messages in
            messages.indices.last.flatMap { messages[$0].role == .assistant && messages[$0].status == .complete ? $0 : nil }
        }
    }

    public func rate(_ turn: ConversationTurn.ID, _ feedback: Feedback) {
        guard let currentID else { return }
        do {
            try threads.change(currentID) { conversation in
                guard let index = conversation.messages.firstIndex(where: { $0.id == turn }) else { return }
                conversation.messages[index].feedback = feedback
            }
        } catch {
            Log.failure("ConversationUnsaved", detail: String(describing: error))
            show(.unsaved)
        }
    }

    private func rerun(choices: PrivacyChoices, profile: UserProfile?, brief: AreaBrief?, pick: ([Message]) -> Int?) async -> Bool {
        load()
        guard let scope else { return false }
        let stored = messages.messages(for: scope)
        guard busy == false, let index = pick(stored),
              index > 0, stored[index - 1].role == .user else { return false }
        let question = stored[index - 1]
        do {
            try messages.remove([question.id, stored[index].id], from: scope)
        } catch {
            return false
        }
        return await run(question.text, files: ThreadEngine.attachments(question), choices: choices, profile: profile, brief: brief) ?? false
    }

    public func confirm(_ change: StockChange) async {
        guard let scope, change.state == .pending, let stock, performing.insert(change.id).inserted else { return }
        defer { performing.remove(change.id) }
        var settled = change
        Self.settle(&settled.state, &settled.outcome, await stock.perform(change))
        replace(.stockChange(settled), id: change.id, in: scope)
    }

    public func cancel(_ change: StockChange) {
        guard let scope, change.state == .pending else { return }
        var settled = change
        settled.state = .cancelled
        replace(.stockChange(settled), id: change.id, in: scope)
    }

    public func revise(_ change: StockChange, ask: String) {
        cancel(change)
        draft = ask
    }

    public func confirm(_ proposal: Proposal) async {
        guard let scope, proposal.state == .pending, proposal.confirmable, let proposals, performing.insert(proposal.id).inserted else { return }
        defer { performing.remove(proposal.id) }
        var settled = proposal
        Self.settle(&settled.state, &settled.outcome, await proposals.perform(proposal))
        replace(.proposal(settled), id: proposal.id, in: scope)
    }

    public func cancel(_ proposal: Proposal) {
        guard let scope, proposal.state == .pending else { return }
        var settled = proposal
        settled.state = .cancelled
        replace(.proposal(settled), id: proposal.id, in: scope)
    }

    public func revise(_ proposal: Proposal, ask: String) {
        cancel(proposal)
        draft = ask
    }

    private static func settle(_ state: inout ProposalState, _ outcome: inout String?, _ result: ProposalOutcome) {
        switch result {
        case .done(let text):
            state = .done
            outcome = text
        case .failed(let text):
            state = .failed
            outcome = text
        }
    }

    private func replace(_ settled: ContentBlock, id: UUID, in scope: ConversationScope) {
        func held(_ block: ContentBlock) -> Bool {
            switch block {
            case .stockChange(let change): change.id == id
            case .proposal(let proposal): proposal.id == id
            default: false
            }
        }
        for message in messages.messages(for: scope) where message.blocks.contains(where: held) {
            let blocks = message.blocks.map { held($0) ? settled : $0 }
            do {
                try messages.updateAssistantTurn(id: message.id, blocks: blocks, status: message.status, in: scope)
            } catch {
                Log.failure("ConversationUnsaved", detail: String(describing: error))
                show(.unsaved)
            }
            return
        }
    }

    public func stop() {
        engine.cancel()
    }

    public func dismiss() {
        let closing = deleted != nil && note.map { if case .deleted = $0 { true } else { false } } == true
        let dropped = closing ? ThreadEngine.attachmentPaths(deleted?.conversation.messages ?? []) : []
        if closing { deleted = nil }
        note = nil
        sweep(dropped)
    }

    private func closeUndo() {
        if case .deleted = note { dismiss() }
    }

    private func show(_ next: Toast) {
        if case .deleted = next {} else { closeUndo() }
        note = next
        noteSerial += 1
    }

    private func sweep(_ dropped: Set<String>) {
        guard dropped.isEmpty == false, threads.unreadable == 0, let stored = try? messages.attachmentPaths() else { return }
        let held = ThreadEngine.attachmentPaths(deleted?.conversation.messages ?? []).union(pending.map(\.file.relativePath))
        attachments.sweep(dropped.subtracting(stored).subtracting(held))
    }

    private func run(_ text: String, files: [AttachmentRef], choices: PrivacyChoices, profile: UserProfile?,
                     brief: AreaBrief?) async -> Bool? {
        load()
        guard let scope else { return false }
        let unopened = preview == nil
        busy = true
        running = scope
        let reading = privacy.current()
        if reading.readable == false { show(.privacyUnreadable) }
        var knowledge: ActiveKnowledge?
        if choices.assistantOff == false { knowledge = await packs?.knowledge() }
        let touched = current?.mentions ?? []
        let context = ConversationContext(focusedProjectID: touched.first { $0.kind == .project }?.key, profile: profile, knowledge: knowledge,
                                          brief: brief, mentions: touched, areas: areas, actorUserID: actor)
        let saved: Bool
        do {
            try await engine.send(text, scope: scope, context: context,
                                  privacy: PrivacySnapshot(choices: choices, settings: reading.settings), attachments: files)
            saved = true
        } catch {
            Log.failure("ConversationUnsaved", detail: String(describing: error))
            saved = false
        }
        busy = false
        running = nil
        if saved, self.scope == scope { answeredHere += 1 }
        guard saved else {
            if self.scope == scope, draft.isEmpty { draft = text }
            show(.unsaved)
            return nil
        }
        guard let last = messages.messages(for: scope).last else { return false }
        let complete = last.role == .assistant && last.status == .complete
        if complete, unopened, preview == nil, self.scope == scope, let turn = turns.last, let found = CitationEngine.located(turn.blocks) {
            if let located { located(found) } else { preview = found }
        }
        return complete
    }

    static func settled(_ message: Message) -> Message {
        guard message.status == .streaming else { return message }
        var copy = message
        copy.id = UUID()
        copy.status = .failed("")
        return copy
    }
}
