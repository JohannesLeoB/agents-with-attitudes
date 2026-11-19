import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct ConversationLane: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession
    @State private var scrolled = false
    @State private var flash: OrbMood?
    @State private var flashing: Task<Void, Never>?
    @State private var sleeping = false
    @State private var peeking = false
    @State private var peekTask: Task<Void, Never>?
    @State private var critiquing = false

    private var chat: ChatState { session.conversation }

    private var desk: DeskState { session.desk }

    private var title: String {
        guard let current = chat.current else { return appearance.string("assistant.area.new") }
        return current.title.split(whereSeparator: \.isNewline).first.map(String.init) ?? current.title
    }

    private var phase: ConversationPhase { chat.phase }

    private var files: Int { session.conversationFiles.count }

    private var rating: AnswerRating? {
        chat.turns.last { $0.kind == .assistant }.map { AnswerRating(turn: $0.id, feedback: $0.feedback) }
    }

    private var stateLine: String { Self.stateLine(phase, files: files, appearance: appearance) }

    static func stateLine(_ phase: ConversationPhase, files: Int, appearance: Appearance) -> String {
        switch phase {
        case .ready: files > 0 ? appearance.count("assistant.state.readyFiles", files) : appearance.string("assistant.area.ready")
        case .listening: appearance.string("assistant.state.listening")
        case .thinking(let step): step.map { appearance.format("assistant.state.thinkingStep", $0) } ?? appearance.string("assistant.state.thinking")
        case .answering: appearance.string("assistant.state.answering")
        case .filing: appearance.string("assistant.state.filing")
        case .failed: appearance.string("assistant.state.failed")
        }
    }

    private var orbMood: OrbMood {
        if let flash { return flash }
        if critiquing { return .listen }
        switch phase {
        case .ready: return sleeping ? .sleep : .open
        case .listening: return .curious
        case .thinking: return .open
        case .answering: return .listen
        case .filing: return .joy
        case .failed: return .low
        }
    }

    private var orbLook: CGSize {
        if peeking { return SheetValues.orbLookFile }
        switch phase {
        case .listening: return SheetValues.orbLookTyping
        case .thinking: return SheetValues.orbLookThink
        case .filing: return SheetValues.orbLookFiles
        case .ready, .answering, .failed: return .zero
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            head
            content
            composer
        }
        .task(id: session.assembly.folders.connected) {
            if session.assembly.projects.projects.isEmpty { await session.assembly.projects.reload() }
        }
        .typeStyle(Tokens.TextStyle.body)
        .foregroundStyle(appearance.color(\.ink))
        .environment(\.assistantSurface, .lane)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .assistantDrop(session)
        .onAppear { chat.load() }
        .onPreferenceChange(AssistantCritique.self) { [critiquing = $critiquing] value in critiquing.wrappedValue = value }
        .onChange(of: rating) { old, next in
            guard let old, let next, old.turn == next.turn, old.feedback != next.feedback, let feedback = next.feedback else { return }
            show(feedback == .helpful ? .joy : .low)
        }
        .onChange(of: chat.busy) { was, now in if was && !now && phase != .failed { show(.joy) } }
        .onChange(of: chat.preview) { _, next in if next != nil { peek() } }
        .task(id: phase) { await doze() }
        .onChange(of: orbMood, initial: true) { _, mood in session.orbMood = mood }
        .onDisappear { session.orbMood = nil }
    }

    private func show(_ mood: OrbMood) {
        flashing?.cancel()
        flash = mood
        flashing = Task {
            try? await Task.sleep(for: .seconds(Tokens.Duration.blobMoodHold))
            guard !Task.isCancelled else { return }
            flash = nil
        }
    }

    private func peek() {
        peekTask?.cancel()
        peeking = true
        peekTask = Task {
            try? await Task.sleep(for: .seconds(Tokens.Duration.orbPeek))
            guard !Task.isCancelled else { return }
            peeking = false
        }
    }

    private func doze() async {
        sleeping = false
        guard phase == .ready else { return }
        try? await Task.sleep(for: .seconds(Tokens.Duration.orbSleep))
        guard !Task.isCancelled else { return }
        sleeping = true
    }

    private var head: some View {
        LaneHead(scrolled: scrolled, lane: .center, fold: LaneFold(desk: desk, lane: .center, name: title)) {
            HStack(spacing: Raster.gap) {
                OrbFace(mood: orbMood, look: orbLook, busy: flash == nil && orbMood == .open && chat.busy)
                HeaderTitle(text: Text(verbatim: title), detail: Text(verbatim: stateLine),
                            detailTone: phase == .failed ? \.signal : \.inkTertiary, help: Text(verbatim: chat.current?.title ?? title))
                    .accessibilityAddTraits(.updatesFrequently)
            }
        } actions: {
            if let current = chat.current {
                SymbolButton(help: appearance.string(current.pinned ? "assistant.area.unpin" : "assistant.area.pin"), glyph: .pin,
                             selected: current.pinned) { chat.pin(current.id) }
                SymbolButton(help: appearance.string("assistant.area.delete"), glyph: .trash) { chat.delete(current.id) }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        let turns = chat.turns
        if turns.isEmpty {
            ContentPlaceholder(kind: .empty, title: appearance.text("assistant.area.new"), text: appearance.text("assistant.area.start")) {
                Glyph(.compose)
            } action: {
                EmptyView()
            }
        } else {
            ScrollView(.vertical) {
                VStack(spacing: CGFloat(Tokens.Spacing.step16)) {
                    ForEach(turns) { turn in
                        AssistantMessage(turn: turn, last: turn.id == turns.last?.id, retry: session.retryAssistant, decide: session.decideStock,
                                         settle: session.settleProposal, ask: session.askProposal)
                    }
                }
                .frame(maxWidth: CGFloat(Tokens.Size.conversationColumn))
                .padding(.horizontal, Raster.listInset)
                .padding(.vertical, Raster.contentTop)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.never)
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            .defaultScrollAnchor(.bottom, for: .sizeChanges)
            .defaultScrollAnchor(.top, for: .alignment)
            .scrollEdge($scrolled)
            .id(chat.currentID)
        }
    }

    private var composer: some View {
        VStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            if session.assistantOff || session.claudeFailed {
                BlockNotice(kind: .warning, title: appearance.text(session.assistantOff ? "shell.assistantCard.off" : "shell.assistantPanel.failed")) {
                    TextButton(label: appearance.text("mail.draft.grant.act"), kind: .neutral) {
                        if session.assistantOff { session.openAssistantSettings() } else { session.openClaudeSettings() }
                    }
                }
            }
            if !chat.mentions.isEmpty || chat.mentioning != nil {
                AssistantMentions(session: session)
            }
            if !chat.pending.isEmpty {
                ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step8)) {
                    ForEach(chat.pending) { pending in
                        AssistantAttachment(name: pending.file.fileName) { chat.removePending(pending.id) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            AssistantInput(conversation: chat, off: session.assistantOff, files: session.assistantFiles, attach: session.attachToAssistant,
                           send: session.askAssistant, close: {})
        }
        .frame(maxWidth: CGFloat(Tokens.Size.conversationColumn))
        .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
        .padding(.bottom, CGFloat(Tokens.Spacing.step16))
        .padding(.top, CGFloat(Tokens.Spacing.step8))
        .frame(maxWidth: .infinity)
    }
}

private struct AnswerRating: Equatable {
    let turn: ConversationTurn.ID
    let feedback: Feedback?
}
