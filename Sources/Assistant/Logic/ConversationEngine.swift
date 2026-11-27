import Core
import Design
import Foundation
import Storage
import os

@MainActor
public final class ConversationEngine {
    static let cutOffStop = "max_tokens"
    static let refusalStop = "refusal"
    static let pauseStop = "pause_turn"
    static let usageLog = Logger(subsystem: Log.subsystem, category: "assistant.usage")

    private let messages: any MessagePort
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

    public init(messages: any MessagePort, provider: any ConversationPort, registry: ToolRegistry, text: any TextPort,
                summaries: (any SummaryPort)? = nil, log: (any ToolAuditPort)? = nil,
                skills: SkillStore? = nil, memory: MemoryStore? = nil, toolTimeout: Duration = .seconds(15)) {
        self.messages = messages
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
                     now: Date = Date()) async throws {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false || attachments.isEmpty == false, isResponding == false else { return }
        isResponding = true
        defer { isResponding = false }

        let attachmentBlocks: [ContentBlock] = attachments.map {
            AttachmentKind(mimeType: $0.mimeType) == .image ? .image($0) : .document($0)
        }
        let user = Message(role: .user, blocks: (trimmed.isEmpty ? [] : [.text(trimmed)]) + attachmentBlocks)
        let placeholder = Message(role: .assistant, blocks: [.text("")], status: .streaming)
        try messages.append(user, to: scope)
        do {
            try messages.append(placeholder, to: scope)
        } catch {
            try? messages.remove([user.id], from: scope)
            throw error
        }
        if privacy.assistantOff {
            settle(placeholder.id, blocks: [.text(say("assistant.engine.assistantOff"))], status: .complete, in: scope)
            return
        }

        let task = Task { [weak self] in
            guard let self else { return }
            do {
                let turn = await self.prepareTurn(placeholder: placeholder.id, scope: scope, context: context, privacy: privacy,
                                                  now: now)
                let outcome = try await self.run(turn)
                let sources: [ContentBlock] = outcome.sources.isEmpty ? [] : [.sources(outcome.sources)]
                let compaction: [ContentBlock] = outcome.compaction.map { [$0] } ?? []
                let blocks = compaction + outcome.activities + [.text(outcome.answer)] + outcome.files.map(ContentBlock.answerFile) + sources
                try self.messages.updateAssistantTurn(id: placeholder.id, blocks: self.kept(blocks, in: placeholder.id, scope: scope),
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
                             now: Date) async -> Turn {
        let persisted = messages.messages(for: scope).filter { $0.id != placeholder }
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

        let allowedTools = ToolAccessEngine.allowed(registry.tools, privacy: privacy, kits: context.brief?.kits)
        let system = Grounding.systemPrompt(
            Grounding.Input(
                profile: context.profile, brief: context.brief, conversationSummary: prepared.summary, now: now,
                tools: allowedTools, chatFilesEnabled: privacy.chatFiles,
                knowledge: context.knowledge,
                skills: earth ? skills?.all() ?? [] : [], memory: earth ? memory?.index() : nil, toolSearch: current,
                waiting: registry.waiting, mentions: context.mentions, areas: context.areas),
            text: text)
        let definitions = allowedTools.map { ToolDefinition(tool: $0, text: text) }
        return Turn(
            convo: prepared.convo, system: system, definitions: definitions, web: ToolDefinition.web,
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
        let reply = try await provider.respond(ConversationRequest(messages: [turn], system: say("assistant.summary.system")))
        return reply.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func run(_ turn: Turn) async throws -> Outcome {
        var convo = turn.convo
        var activities: [ContentBlock] = []
        var container: String?
        var trail = WebTrail(timed: true)
        var found: [WebSource] = []
        var compaction: ContentBlock?
        var files: [AnswerFile] = []
        var answered: [ContentBlock] = []
        var prose = Prose()
        var proofs: [String] = convo.compactMap { $0.role == .user ? $0.text : nil }
        var sources: [ProvenanceEngine.Source] = convo.compactMap {
            $0.role == .user ? ProvenanceEngine.Source(label: say("assistant.source.userMessage"), text: $0.text) : nil
        }
        while true {
            try Task.checkCancellation()
            let reply = try await streamed(ConversationRequest(
                messages: convo, system: turn.system, tools: turn.web + turn.definitions, sharesFiles: turn.sharesFiles,
                container: container), turn: turn, trail: &trail, activities: &activities, prose: &prose)
            if let usage = reply.usage { report(usage.counted, model: usage.model, toolCount: turn.definitions.count) }
            container = reply.container ?? container
            compaction = reply.blocks.last(where: ContentEngine.isCompaction) ?? compaction
            found = ContentEngine.merge(found, ContentEngine.sources(in: reply.blocks))
            answered += reply.blocks

            if reply.stop == Self.pauseStop {
                convo.append(Message(role: .assistant, blocks: reply.blocks))
                continue
            }
            let uses = reply.stop == Self.cutOffStop ? [] : reply.toolUses
            if uses.isEmpty {
                let answer = CitationEngine.cited(answered, sources: found) ?? prose.text.trimmingCharacters(in: .whitespacesAndNewlines)
                return Outcome(answer: finish(answer, stop: reply.stop), activities: activities, sources: found,
                               compaction: compaction, files: files)
            }

            convo.append(Message(role: .assistant, blocks: reply.blocks))
            answered = []
            prose = Prose()
            messages.updateStreamingText(id: turn.placeholderID, text: "", in: turn.conversation)

            var resultBlocks: [ContentBlock] = []
            for use in uses {
                let label = blockedLabel(name: use.name, turn: turn) ?? activityLabel(name: use.name, inputJSON: use.inputJSON)
                showActivities(activities + [.toolRunning(label: runningLabel(name: use.name))], turn: turn)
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
                let proof = ProvenanceEngine.ProofText(proofs)
                var summary = rendered
                var withheld: [Int] = []
                for (index, card) in result.cards.enumerated() {
                    guard let subject = Self.subject(of: card) else { continue }
                    let verdict = ProvenanceEngine.check(subject, proof: proof)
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
            showActivities(activities, turn: turn)
        }
    }

    private func showActivities(_ activities: [ContentBlock], turn: Turn) {
        messages.updateStreamingActivities(id: turn.placeholderID, activities: kept(activities, in: turn.placeholderID, scope: turn.conversation),
                                           in: turn.conversation)
    }

    private func kept(_ blocks: [ContentBlock], in id: UUID, scope: ConversationScope) -> [ContentBlock] {
        let stored = messages.messages(for: scope).first { $0.id == id }?.blocks ?? []
        return blocks.map { block in stored.first { Self.settles($0, block) } ?? block }
    }

    static func settles(_ stored: ContentBlock, _ block: ContentBlock) -> Bool {
        switch (stored, block) {
        case (.stockChange(let held), .stockChange(let fresh)): held.id == fresh.id && held.state != .pending
        case (.proposal(let held), .proposal(let fresh)): held.id == fresh.id && held.state != .pending
        default: false
        }
    }

    private func shown(_ id: UUID, in scope: ConversationScope) -> [ContentBlock] {
        let blocks = messages.messages(for: scope).first { $0.id == id }?.blocks ?? []
        return blocks.filter {
            switch $0 {
            case .text, .toolRunning: false
            default: true
            }
        }
    }

    private func settle(_ id: UUID, blocks: [ContentBlock], status: TurnStatus, in scope: ConversationScope) {
        do {
            try messages.updateAssistantTurn(id: id, blocks: blocks, status: status, in: scope)
        } catch {
            Log.failure("ConversationUnsaved", detail: String(describing: error))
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

    private struct Prose {
        var text = ""
        var paragraph = false
    }

    private struct Streamed {
        var blocks: [ContentBlock] = []
        var stop: String?
        var container: String?
        var usage: (counted: TokenUsage, model: String)?

        var toolUses: [ToolUse] {
            blocks.compactMap { block in
                guard case .toolUse(let id, let name, let inputJSON) = block else { return nil }
                return ToolUse(id: id, name: name, inputJSON: inputJSON)
            }
        }
    }

    private func streamed(_ request: ConversationRequest, turn: Turn, trail: inout WebTrail, activities: inout [ContentBlock],
                          prose: inout Prose) async throws -> Streamed {
        var reply = Streamed()
        let clock = ContinuousClock()
        let frame = Duration.seconds(Tokens.Duration.streamFrame)
        var shown = clock.now - frame
        var pending = false
        func show() {
            messages.updateStreamingText(id: turn.placeholderID, text: prose.text, in: turn.conversation)
            shown = clock.now
            pending = false
        }
        for try await part in provider.stream(request) {
            switch part {
            case .text(let delta):
                if prose.paragraph { prose.text += "\n\n" }
                prose.paragraph = false
                prose.text += delta
                pending = true
                if clock.now - shown >= frame { show() }
            case .block(let block):
                if pending { show() }
                reply.blocks.append(block)
                if ContentEngine.isText(block) == false { prose.paragraph = prose.text.isEmpty == false }
                let steps = trail.read([block])
                if steps.isEmpty, let kind = trail.running {
                    let label = say(kind == .search ? "assistant.running.webSearch" : "assistant.running.webFetch")
                    showActivities(activities + [.toolRunning(label: label)], turn: turn)
                    continue
                }
                guard steps.isEmpty == false else { continue }
                activities += steps.map(webActivity)
                showActivities(activities, turn: turn)
            case .container(let id):
                reply.container = id
            case .stop(let reason):
                reply.stop = reason
            case .usage(let counted, let model):
                reply.usage = (counted, model)
            }
        }
        if pending { show() }
        try Task.checkCancellation()
        return reply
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
        log?.log(connectorID: registry.manifest.identifier(forTool: name), actorUserID: actor,
                 action: result.isError ? .error : .success, errorMessage: result.isError ? rendered : nil,
                 summary: "tool-call:\(name):v\(ToolManifest.version)")
    }

    private func report(_ usage: TokenUsage?, model: String, toolCount: Int) {
        guard let usage else { return }
        Self.usageLog.info("usage model=\(model, privacy: .public) input=\(usage.input, privacy: .public) cacheRead=\(usage.cacheRead, privacy: .public) cacheWrite=\(usage.cacheWrite, privacy: .public) output=\(usage.output, privacy: .public) cachePercent=\(Int(usage.cacheShare * 100), privacy: .public) tools=\(toolCount, privacy: .public)")
    }

    static func isGatedDraft(_ card: ContentBlock) -> Bool {
        switch card {
        case .contactDraft: true
        case .proposal(let proposal):
            switch proposal.action {
            case .mailDraft, .contact, .event: true
            default: false
            }
        default: false
        }
    }

    static func subject(of card: ContentBlock) -> ProvenanceEngine.Subject? {
        switch card {
        case .proposal(let proposal):
            switch proposal.action {
            case .mailDraft(let draft): ProvenanceEngine.subject(draft)
            case .contact(let draft): ProvenanceEngine.subject(draft)
            case .event(let draft): ProvenanceEngine.subject(draft)
            default: nil
            }
        case .contactDraft(let draft): ProvenanceEngine.subject(draft)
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
