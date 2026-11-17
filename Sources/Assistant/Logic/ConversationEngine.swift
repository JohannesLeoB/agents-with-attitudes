import Core
import Foundation
import Storage
import os

@MainActor
public final class ConversationEngine {
    static let cutOffStop = "max_tokens"
    static let refusalStop = "refusal"
    static let pauseStop = "pause_turn"
    static let usageLog = Logger(subsystem: Log.subsystem, category: "assistant.usage")

    private let chat: any ChatPort
    private let provider: any ConversationPort
    private let text: any TextPort
    private let summaries: (any SummaryPort)?
    private let skills: SkillStore?
    private let memory: MemoryStore?
    private let log: (any ToolAuditPort)?
    private let toolTimeout: Duration
    private var registry: ToolRegistry
    private var categoryObserver: (@MainActor (Set<PrivacyCategory>) -> Void)?
    private var activeTask: Task<Void, Never>?

    private(set) var isResponding = false

    public init(chat: any ChatPort, provider: any ConversationPort, registry: ToolRegistry, text: any TextPort,
                summaries: (any SummaryPort)? = nil, log: (any ToolAuditPort)? = nil,
                skills: SkillStore? = nil, memory: MemoryStore? = nil, toolTimeout: Duration = .seconds(15)) {
        self.chat = chat
        self.provider = provider
        self.registry = registry
        self.text = text
        self.summaries = summaries
        self.skills = skills
        self.memory = memory
        self.log = log
        self.toolTimeout = toolTimeout
    }

    public func update(registry: ToolRegistry) {
        self.registry = registry
        categoryObserver?(registry.categories)
    }

    func observeCategories(_ observer: @escaping @MainActor (Set<PrivacyCategory>) -> Void) {
        categoryObserver = observer
        observer(registry.categories)
    }

    func cancel() {
        activeTask?.cancel()
    }

    func send(_ message: String, scope: ConversationScope, context: ConversationContext = ConversationContext(),
                     privacy: PrivacySnapshot = PrivacySnapshot(), attachments: [AttachmentRef] = [],
                     toolsEnabled: Bool = true, now: Date = Date()) async {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false || attachments.isEmpty == false, isResponding == false else { return }
        isResponding = true
        defer { isResponding = false }

        let attachmentBlocks: [ContentBlock] = attachments.map {
            AttachmentKind(mimeType: $0.mimeType) == .image ? .image($0) : .document($0)
        }
        let user = Message(role: .user, blocks: (trimmed.isEmpty ? [] : [.text(trimmed)]) + attachmentBlocks)
        let placeholder = Message(role: .assistant, blocks: [.text("")], status: .streaming)
        do {
            try chat.append(user, to: scope)
            try chat.append(placeholder, to: scope)
        } catch {
            return
        }
        if privacy.assistantOff {
            settle(placeholder.id, blocks: [.text(say("assistant.engine.assistantOff"))], status: .complete, in: scope)
            return
        }

        let task = Task { [weak self] in
            guard let self else { return }
            do {
                let turn = await self.prepareTurn(placeholder: placeholder.id, scope: scope, context: context, privacy: privacy,
                                                  toolsEnabled: toolsEnabled, now: now)
                let outcome = try await self.run(turn)
                let sources: [ContentBlock] = outcome.sources.isEmpty ? [] : [.sources(outcome.sources)]
                let compaction: [ContentBlock] = outcome.compaction.map { [$0] } ?? []
                try self.chat.updateAssistantTurn(id: placeholder.id,
                                                  blocks: compaction + outcome.activities + [.text(outcome.answer)]
                                                      + outcome.files.map(ContentBlock.answerFile) + sources,
                                                  status: .complete, in: scope)
            } catch {
                guard Task.isCancelled == false, error is CancellationError == false else {
                    self.settle(placeholder.id, blocks: self.shown(placeholder.id, in: scope) + [.text(self.say("assistant.engine.cancelled"))],
                                status: .complete, in: scope)
                    return
                }
                let failure = self.describe(error)
                self.settle(placeholder.id, blocks: [.text(failure)], status: .failed(failure), in: scope)
            }
        }
        activeTask = task
        await task.value
        activeTask = nil
    }

    struct Turn {
        var convo: [Message]
        let system: String
        let definitions: [ToolDefinition]
        let web: [ToolDefinition]
        let allowed: Set<String>
        let scope: ToolScope
        let actor: String
        let placeholderID: UUID
        let conversation: ConversationScope
        let disabled: Set<PrivacyCategory>
        let sharesFiles: Bool
        let sharesEarth: Bool
    }

    struct Outcome {
        let answer: String
        let activities: [ContentBlock]
        var sources: [WebSource] = []
        var compaction: ContentBlock?
        var files: [AnswerFile] = []
    }

    func say(_ key: String, _ arguments: String...) -> String {
        text.text(key, arguments)
    }

    private func prepareTurn(placeholder: UUID, scope: ConversationScope, context: ConversationContext, privacy: PrivacySnapshot,
                             toolsEnabled: Bool, now: Date) async -> Turn {
        let persisted = chat.messages(for: scope).filter { $0.id != placeholder }
        let current = await provider.compacts()
        let prepared: (convo: [Message], summary: String?)
        if privacy.shares(.chat) == false {
            prepared = (Array(persisted.suffix(1)), nil)
        } else if current {
            prepared = (SummaryEngine.sinceCompaction(persisted), nil)
        } else {
            prepared = await prepareSummary(SummaryEngine.trimToUserStart(persisted), scope: scope)
        }
        let earth = privacy.shares(.earth)

        let allowedTools = toolsEnabled ? ToolAccessEngine.allowed(registry.tools, privacy: privacy, kits: context.brief?.kits) : []
        let system = Grounding.systemPrompt(
            Grounding.Input(
                profile: context.profile, brief: context.brief, focusedProjectID: context.focusedProjectID,
                conversationSummary: prepared.summary, signals: context.signals, projects: context.projects, now: now,
                tools: allowedTools, toolsEnabled: toolsEnabled, chatFilesEnabled: privacy.chatFiles,
                knowledge: privacy.shares(.catalogCalculation) ? context.knowledge : nil,
                skills: earth ? skills?.all() ?? [] : [], memory: earth ? memory?.index() : nil, toolSearch: current,
                waiting: registry.waiting, mentions: context.mentions, areas: context.areas),
            text: text)
        let definitions = allowedTools.map { ToolDefinition(tool: $0, text: text) }
        return Turn(
            convo: prepared.convo, system: system, definitions: definitions, web: toolsEnabled ? ToolDefinition.web : [],
            allowed: Set(allowedTools.map(\.name)),
            scope: context.scope, actor: context.actorUserID, placeholderID: placeholder,
            conversation: scope, disabled: privacy.settings.disabled, sharesFiles: privacy.chatFiles, sharesEarth: earth)
    }

    private func prepareSummary(_ windowed: [Message], scope: ConversationScope) async -> (convo: [Message], summary: String?) {
        guard let summaries else { return (windowed, nil) }
        do {
            let existing = try summaries.summary(for: scope)
            switch SummaryEngine.plan(windowed: windowed, existing: existing) {
            case .passthrough:
                return (windowed, nil)
            case .reuse(let tail, let summary):
                return (tail, summary)
            case .distill(let tail, let batch, let previous, let covered):
                let merged = try await distill(previous: previous, batch: batch)
                try summaries.save(ConversationSummary(scopeKey: scope.rawKey, summaryText: merged,
                                              coveredThroughMessageID: covered, updatedAt: Date()))
                return (tail, merged)
            }
        } catch {
            return (windowed, nil)
        }
    }

    private func distill(previous: String?, batch: [Message]) async throws -> String {
        let transcript = SummaryEngine.transcript(batch, text: text)
        let existing = previous.flatMap { $0.isEmpty ? nil : $0 } ?? say("assistant.summary.none")
        let turn = Message.text(say("assistant.summary.turn", existing, transcript), role: .user)
        let reply = try await provider.respond(ChatRequest(messages: [turn], system: say("assistant.summary.system")))
        return reply.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func run(_ turn: Turn) async throws -> Outcome {
        if turn.definitions.isEmpty { return try await streamingAnswer(turn) }
        var convo = turn.convo
        var activities: [ContentBlock] = []
        var container: String?
        var trail = WebTrail()
        var found: [WebSource] = []
        var compaction: ContentBlock?
        var files: [AnswerFile] = []
        var proofs: [String] = convo.compactMap { $0.role == .user ? $0.text : nil }
        var sources: [ProvenanceEngine.Source] = convo.compactMap {
            $0.role == .user ? ProvenanceEngine.Source(label: say("assistant.source.userMessage"), text: $0.text) : nil
        }
        while true {
            try Task.checkCancellation()
            let reply = try await provider.respond(ChatRequest(
                messages: convo, system: turn.system, tools: turn.web + turn.definitions, sharesFiles: turn.sharesFiles,
                container: container))
            report(reply.usage, model: reply.model ?? "", toolCount: turn.definitions.count)
            container = reply.container ?? container
            compaction = reply.content.last(where: ContentEngine.isCompaction) ?? compaction
            activities += trail.read(reply.content).map(webActivity)
            found = ContentEngine.merge(found, ContentEngine.sources(in: reply.content))

            if reply.stopReason == Self.pauseStop {
                convo.append(Message(role: .assistant, blocks: reply.content))
                chat.updateStreamingActivities(id: turn.placeholderID, activities: activities, in: turn.conversation)
                continue
            }
            if reply.toolUses.isEmpty {
                let answer = CitationEngine.cited(reply.content, sources: found) ?? reply.text
                return Outcome(answer: finish(answer, stop: reply.stopReason), activities: activities, sources: found,
                               compaction: compaction, files: files)
            }

            convo.append(Message(role: .assistant, blocks: reply.content))

            var resultBlocks: [ContentBlock] = []
            for use in reply.toolUses {
                let label = blockedLabel(name: use.name, turn: turn) ?? activityLabel(name: use.name, inputJSON: use.inputJSON)
                chat.updateStreamingActivities(
                    id: turn.placeholderID, activities: activities + [.toolRunning(label: runningLabel(name: use.name))],
                    in: turn.conversation)
                let started = ContinuousClock.now
                let result = await runWithTimeout(use, turn: turn)
                let seconds = started.duration(to: .now) / .seconds(1)
                let rendered = result.render(text)
                audit(use.name, actor: turn.actor, result: result, rendered: rendered)
                files = AnswerFileEngine.merged(files, AnswerFileEngine.files(name: use.name, input: ToolInput(json: use.inputJSON),
                                                                             cards: result.cards, isError: result.isError))

                let isDraftPreview = result.cards.contains(where: Self.isGatedDraft)
                if result.isError == false && isDraftPreview == false {
                    proofs.append(rendered)
                    sources.append(ProvenanceEngine.Source(label: label, text: rendered))
                }
                let evidence = ProvenanceEngine.Evidence(proofs)
                var summary = rendered
                var withheld: [Int] = []
                for (index, card) in result.cards.enumerated() {
                    guard let subject = Self.subject(of: card) else { continue }
                    let verdict = ProvenanceEngine.check(subject, evidence: evidence)
                    guard verdict.isGrounded == false else { continue }
                    summary += ProvenanceEngine.modelHint(verdict, text: text)
                    activities.append(.toolActivity(label: ProvenanceEngine.warnLabel(verdict, text: text), isError: true))
                    withheld.append(index)
                }
                resultBlocks.append(.toolResult(toolUseID: use.id, summary: summary, isError: result.isError))
                activities.append(.toolStep(label: label, isError: result.isError, seconds: seconds))
                for (index, card) in result.cards.enumerated() where withheld.contains(index) == false {
                    activities.append(card)
                    if let subject = Self.subject(of: card),
                       let proof = ProvenanceEngine.provenanceLabel(ProvenanceEngine.provenance(subject, sources: sources), text: text) {
                        activities.append(.toolActivity(label: proof, isError: false))
                    }
                }
            }
            convo.append(Message(role: .user, blocks: resultBlocks))
            chat.updateStreamingActivities(id: turn.placeholderID, activities: activities, in: turn.conversation)
        }
    }

    private func shown(_ id: UUID, in scope: ConversationScope) -> [ContentBlock] {
        let blocks = chat.messages(for: scope).first { $0.id == id }?.blocks ?? []
        return blocks.filter {
            switch $0 {
            case .text, .toolRunning: false
            default: true
            }
        }
    }

    private func settle(_ id: UUID, blocks: [ContentBlock], status: TurnStatus, in scope: ConversationScope) {
        do {
            try chat.updateAssistantTurn(id: id, blocks: blocks, status: status, in: scope)
        } catch {
            Log.failure("ChatUnsaved", detail: String(describing: error))
        }
    }

    private func runWithTimeout(_ use: ToolUse, turn: Turn) async -> ToolResult {
        let registry = registry
        let timeout = toolTimeout
        var scoped = turn.scope
        scoped.conversation = turn.conversation.thread
        scoped.earth = turn.sharesEarth
        let scope = scoped
        let allowed = turn.allowed
        do {
            return try await Deadline.run(timeout) {
                await registry.run(name: use.name, inputJSON: use.inputJSON, scope: scope, allowed: allowed)
            }
        } catch is CancellationError {
            return .failure("assistant.engine.cancelled")
        } catch {
            return .failure("assistant.engine.toolTimeout")
        }
    }

    private func streamingAnswer(_ turn: Turn) async throws -> Outcome {
        var convo = turn.convo
        var container: String?
        var trail = WebTrail(timed: true)
        var activities: [ContentBlock] = []
        var found: [WebSource] = []
        var compaction: ContentBlock?
        var answered: [ContentBlock] = []
        var accumulated = ""
        var paragraph = false
        while true {
            let stream = provider.stream(ChatRequest(
                messages: convo, system: turn.system, tools: turn.web, sharesFiles: turn.sharesFiles, container: container))
            var blocks: [ContentBlock] = []
            var stop: String?
            for try await part in stream {
                switch part {
                case .text(let delta):
                    if paragraph { accumulated += "\n\n" }
                    paragraph = false
                    accumulated += delta
                    chat.updateStreamingText(id: turn.placeholderID, text: accumulated, in: turn.conversation)
                case .block(let block):
                    blocks.append(block)
                    if ContentEngine.isText(block) == false { paragraph = accumulated.isEmpty == false }
                    let steps = trail.read([block])
                    if steps.isEmpty, let kind = trail.running {
                        let label = say(kind == .search ? "assistant.running.webSearch" : "assistant.running.webFetch")
                        chat.updateStreamingActivities(id: turn.placeholderID, activities: activities + [.toolRunning(label: label)],
                                                       in: turn.conversation)
                        continue
                    }
                    guard steps.isEmpty == false else { continue }
                    activities += steps.map(webActivity)
                    chat.updateStreamingActivities(id: turn.placeholderID, activities: activities, in: turn.conversation)
                case .container(let id):
                    container = id
                case .stop(let reason):
                    stop = reason
                }
            }
            try Task.checkCancellation()
            found = ContentEngine.merge(found, ContentEngine.sources(in: blocks))
            compaction = blocks.last(where: ContentEngine.isCompaction) ?? compaction
            answered += blocks
            guard stop == Self.pauseStop else {
                let answer = CitationEngine.cited(answered, sources: found) ?? accumulated
                return Outcome(answer: finish(answer, stop: stop), activities: activities, sources: found, compaction: compaction)
            }
            convo.append(Message(role: .assistant, blocks: blocks))
        }
    }

    func webActivity(_ step: WebStep) -> ContentBlock {
        let key = switch (step.kind, step.failed) {
        case (.search, false): "assistant.activity.webSearch"
        case (.search, true): "assistant.activity.webSearchFailed"
        case (.fetch, false): "assistant.activity.webFetch"
        case (.fetch, true): "assistant.activity.webFetchFailed"
        }
        let detail = step.kind == .fetch ? WebSource.host(of: step.detail) : step.detail
        return .toolStep(label: say(key, detail), isError: step.failed, seconds: step.seconds)
    }

    func finish(_ answer: String, stop: String?) -> String {
        let empty = answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let note: String? = switch stop {
        case Self.cutOffStop: say("assistant.engine.cutOff")
        case Self.refusalStop: say("assistant.engine.refused")
        default: nil
        }
        guard let note else { return empty ? say("assistant.engine.noAnswer") : answer }
        return empty ? note : answer + "\n\n" + note
    }

    private func audit(_ name: String, actor: String, result: ToolResult, rendered: String) {
        log?.log(integrationID: registry.manifest.identifier(forTool: name), actorUserID: actor,
                 action: result.isError ? .error : .success, errorMessage: result.isError ? rendered : nil,
                 summary: "tool-call:\(name):v\(ToolManifest.version)")
    }

    private func report(_ usage: TokenUsage?, model: String, toolCount: Int) {
        guard let usage else { return }
        Self.usageLog.info("usage model=\(model, privacy: .public) input=\(usage.input, privacy: .public) cacheRead=\(usage.cacheRead, privacy: .public) cacheWrite=\(usage.cacheWrite, privacy: .public) output=\(usage.output, privacy: .public) cachePercent=\(Int(usage.cacheShare * 100), privacy: .public) tools=\(toolCount, privacy: .public)")
    }

    static func isGatedDraft(_ card: ContentBlock) -> Bool {
        switch card {
        case .mailDraft, .contactDraft, .airtableContactDraft: true
        case .proposal(let proposal): if case .mailDraft = proposal.action { true } else { false }
        default: false
        }
    }

    static func subject(of card: ContentBlock) -> ProvenanceEngine.Subject? {
        switch card {
        case .mailDraft(let draft): ProvenanceEngine.subject(draft)
        case .proposal(let proposal): if case .mailDraft(let draft) = proposal.action { ProvenanceEngine.subject(draft) } else { nil }
        case .contactDraft(let draft): ProvenanceEngine.subject(draft)
        case .airtableContactDraft(let draft): ProvenanceEngine.subject(draft)
        default: nil
        }
    }

    func activityLabel(name: String, inputJSON: Data) -> String {
        let input = ToolInput(json: inputJSON)
        let detail = input.text("query").isEmpty ? input.text("path") : input.text("query")
        let base = registry.tool(named: name).map { text.text($0.activityKey, []) } ?? name
        return detail.isEmpty ? base : "\(base) \u{00B7} \(detail)"
    }

    func runningLabel(name: String) -> String {
        say(registry.tool(named: name)?.runningKey ?? "assistant.running.read")
    }

    func blockedLabel(name: String, turn: Turn) -> String? {
        guard turn.allowed.contains(name) == false, let tool = registry.tool(named: name),
              turn.disabled.contains(tool.privacy) else { return nil }
        return say("assistant.activity.categoryOff", say(tool.privacy.key))
    }

    func describe(_ error: any Error) -> String {
        switch error {
        case ClaudeFailure.notConnected: say("assistant.failure.notConnected")
        case ClaudeFailure.rateLimited: say("assistant.failure.rateLimited")
        case ClaudeFailure.overloaded: say("assistant.failure.overloaded")
        case ClaudeFailure.httpError(let code): say("assistant.failure.http", String(code))
        case let failure as ModelListFailure: say("assistant.failure.http", String(failure.status))
        case ClaudeFailure.noModel: say("assistant.failure.noModel")
        case ClaudeFailure.streamInterrupted: say("assistant.failure.interrupted")
        default: say("assistant.failure.generic")
        }
    }
}

enum ToolAccessEngine {
    static func allowed(_ tools: [any ToolPort], privacy: PrivacySnapshot, kits: Set<ToolKit>? = nil) -> [any ToolPort] {
        tools.filter { privacy.shares($0.privacy) && (kits?.contains($0.kit) ?? true) }
    }

    static func names(_ tools: [any ToolPort], privacy: PrivacySnapshot) -> Set<String> {
        Set(allowed(tools, privacy: privacy).map(\.name))
    }
}

enum SummaryEngine {
    static let tailSize = 8
    static let minBatch = 12

    enum Plan: Equatable {
        case passthrough
        case reuse(tail: [Message], summary: String)
        case distill(tail: [Message], batch: [Message], existing: String?, coveredThrough: String)
    }

    static func sinceCompaction(_ messages: [Message]) -> [Message] {
        guard let start = messages.lastIndex(where: { $0.blocks.contains(where: ContentEngine.isCompaction) }) else {
            return trimToUserStart(messages)
        }
        return Array(messages[start...])
    }

    static func trimToUserStart(_ messages: [Message]) -> [Message] {
        var trimmed = messages
        while let first = trimmed.first, first.role != .user { trimmed.removeFirst() }
        return trimmed
    }

    static func plan(windowed: [Message], existing: ConversationSummary?) -> Plan {
        guard windowed.count > tailSize else { return .passthrough }
        let tailStart = windowed.count - tailSize
        let coveredIndex = existing.flatMap { summary in
            windowed.firstIndex { $0.id.uuidString == summary.coveredThroughMessageID }
        } ?? -1
        let batch = coveredIndex + 1 < tailStart ? Array(windowed[(coveredIndex + 1)..<tailStart]) : []
        let tail = trimToUserStart(Array(windowed[tailStart...]))
        if batch.count >= minBatch, let last = batch.last {
            return .distill(tail: tail, batch: batch, existing: existing?.summaryText, coveredThrough: last.id.uuidString)
        }
        if let existing { return .reuse(tail: tail, summary: existing.summaryText) }
        return .passthrough
    }

    static func transcript(_ batch: [Message], text: any TextPort) -> String {
        batch.map { message in
            let role = text.text(message.role == .user ? "assistant.summary.roleUser" : "assistant.summary.roleAssistant", [])
            return "\(role): \(message.text)"
        }.joined(separator: "\n")
    }
}

enum ThreadEngine {
    static func turns(_ messages: [Message]) -> [ChatTurn] {
        messages.map(turn)
    }

    static func turn(_ message: Message) -> ChatTurn {
        let failure: String? = if case .failed(let reason) = message.status { reason } else { nil }
        var blocks = message.blocks.flatMap(blocks).filter { block in
            guard case .text(let value) = block else { return true }
            return value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false && value != failure
        }
        if message.role == .user {
            blocks = blocks.filter(\.isFile) + blocks.filter { $0.isFile == false }
        }
        return ChatTurn(id: message.id, kind: kind(message, failed: failure != nil), blocks: blocks, feedback: message.feedback)
    }

    static func kind(_ message: Message, failed: Bool) -> ChatTurn.Kind {
        if failed { return .failed }
        if message.status == .streaming { return .streaming }
        return message.role == .user ? .user : .assistant
    }

    static func blocks(_ block: ContentBlock) -> [TurnBlock] {
        switch block {
        case .text(let value): [.text(value)]
        case .toolUse, .toolResult: []
        case .toolActivity(let label, let isError): [.activity(label: label, failed: isError, seconds: nil)]
        case .toolStep(let label, let isError, let seconds): [.activity(label: label, failed: isError, seconds: seconds)]
        case .calendarLink(let url): [.draft(DraftSummary(kind: .calendar, title: url))]
        case .contactDraft(let draft): [.draft(DraftSummary(kind: .contact, title: draft.displayName, line: draft.organization ?? draft.email))]
        case .mailDraft(let draft): [.draft(DraftSummary(kind: .mail, title: draft.subject, line: draft.to))]
        case .driveFiles(let links): links.map { .file($0.name) }
        case .estimate(_, _, let minNet, let maxNet, let midNet, let confidence, let evidenceCount):
            [.estimate(minNet: minNet, maxNet: maxNet, midNet: midNet, confidence: confidence, evidenceCount: evidenceCount)]
        case .estimateBreakdown(_, let lines, _): [.breakdown(lines: lines.count)]
        case .airtableContactDraft(let draft): [.draft(DraftSummary(kind: .contact, title: draft.name, line: draft.organization ?? draft.email))]
        case .taskChangeDraft(let draft): [.draft(DraftSummary(kind: .task, title: draft.taskName, line: draft.projectNumber))]
        case .appointmentDraft(let draft): [.draft(DraftSummary(kind: .appointment, title: draft.title, line: draft.location))]
        case .cartDraft(let draft): [.draft(DraftSummary(kind: .cart, title: draft.label, line: draft.articleNumber))]
        case .fileDraft(let draft): [.draft(DraftSummary(kind: .file, title: draft.fileName, line: draft.projectNumber))]
        case .stockChange(let change): [.stockChange(change)]
        case .proposal(let proposal): [.proposal(proposal)]
        case .toolRunning(let label): [.running(label)]
        case .handout(let handout): [.handout(handout)]
        case .image(let ref), .document(let ref): [.answerFile(AnswerFile(name: ref.fileName, place: .attachment(ref)))]
        case .unreadable: [.unreadable]
        case .verbatim: []
        case .sources(let sources): [.sources(sources)]
        case .answerFile(let file): [.answerFile(file)]
        }
    }

    static func attachments(_ message: Message) -> [AttachmentRef] {
        message.blocks.compactMap { block in
            switch block {
            case .image(let ref), .document(let ref): ref
            default: nil
            }
        }
    }
}

public enum UsageEngine {
    static let million = 1_000_000.0
    static let secondsPerDay = 86_400.0

    static func price(_ text: String) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(cleaned), value > 0 else { return nil }
        return value
    }

    public static func estimate(_ totals: UsageTotals, input: String, output: String) -> Double? {
        guard let inputPrice = price(input), let outputPrice = price(output) else { return nil }
        let cost = Double(totals.input) / million * inputPrice + Double(totals.output) / million * outputPrice
        return (cost * 2).rounded() / 2
    }

    public static func days(since: Date, now: Date) -> Int {
        max(0, Int((now.timeIntervalSince(since) / secondsPerDay).rounded(.down)))
    }

    public static func scaled(_ tokens: Int) -> (amount: String, millions: Bool) {
        let value = Double(tokens)
        if value >= million { return (String(format: "%.1f", locale: Locale(identifier: "de"), value / million), true) }
        return (String(Int((value / 1000).rounded())), false)
    }

    public static func money(_ amount: Double) -> String {
        String(format: "%.2f", locale: Locale(identifier: "de"), amount)
    }
}
