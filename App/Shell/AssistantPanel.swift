import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct AssistantPanel: View {
    let session: AppSession
    @Environment(\.appearance) private var appearance
    @State private var whole = CGFloat.zero
    @State private var thread = CGFloat.zero

    private var desk: DeskState { session.desk }

    var body: some View {
        let conversation = session.conversation
        let turns = conversation.turns
        let off = session.assistantOff
        let fixed = max(CGFloat(Tokens.Spacing.step40 + Tokens.Spacing.step28 + Tokens.Spacing.step44), whole - thread)
        let room = CGFloat(desk.blob.panelRoom(window: desk.window, measure: desk.measure)) - fixed
        VStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Rectangle()
                .fill(appearance.color(\.inverseLine))
                .frame(height: CGFloat(Tokens.Size.hairline))
                .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
            if !turns.isEmpty {
                AssistantThread(turns: turns, room: room, retry: session.retryAssistant, decide: session.decideStock, settle: session.settleProposal,
                                ask: session.askProposal)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { thread = $0 }
                    .onDisappear { thread = 0 }
            }
            if !off && session.claudeFailed {
                settingsCard(session.assistantHintKey, offered: true, open: session.openClaudeSettings)
            } else if !off && turns.isEmpty {
                appearance.text(session.assistantHintKey)
                    .foregroundStyle(appearance.color(\.onInverseTertiary))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if off {
                settingsCard("shell.assistantCard.off", offered: session.assistantOffersSettings, open: session.openAssistantSettings)
            }
            if !off {
                AssistantScope(open: session.openAssistantArea, fresh: session.startConversation)
                if !conversation.mentions.isEmpty || conversation.mentioning != nil {
                    AssistantMentions(session: session)
                        .padding(.horizontal, CGFloat(Tokens.Spacing.step4))
                }
            }
            if !conversation.pending.isEmpty {
                ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step8)) {
                    ForEach(conversation.pending) { pending in
                        AssistantAttachment(name: pending.file.fileName) { conversation.removePending(pending.id) }
                    }
                }
                .padding(.horizontal, CGFloat(Tokens.Spacing.step4))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            AssistantInput(conversation: conversation, off: off, files: session.assistantFiles,
                           attach: session.attachToAssistant, send: session.askAssistant, close: desk.close)
        }
        .typeStyle(Tokens.TextStyle.body)
        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
        .padding(.bottom, CGFloat(Tokens.Spacing.step8))
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { whole = $0 }
        .assistantDrop(session)
        .onAppear { session.seeAssistant() }
    }

    private func settingsCard(_ key: String, offered: Bool, open: @escaping () -> Void) -> some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            appearance.text(key)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if offered {
                TextButton(label: appearance.text("mail.draft.grant.act"), kind: .inverse, plate: \.inverseHot, action: open)
            }
        }
        .padding(.vertical, CGFloat(Tokens.Spacing.step8))
        .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
        .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).fill(appearance.color(\.inverseField)))
    }
}

struct AssistantActivity: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let label: String
    let failed: Bool

    var body: some View {
        let dot = CGFloat(Tokens.Spacing.step4)
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Circle()
                .fill(.foreground)
                .frame(width: dot, height: dot)
                .accessibilityHidden(true)
            Text(verbatim: label)
                .fixedSize(horizontal: false, vertical: true)
        }
        .typeStyle(Tokens.TextStyle.caption)
        .foregroundStyle(appearance.color(failed ? surface.ink.primary : surface.ink.tertiary))
    }
}

struct AssistantFeedback: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    @Environment(\.session) private var session
    let turn: ChatTurn
    let last: Bool
    @State private var asking = false
    @State private var copied = false

    static func key(_ feedback: Feedback) -> String {
        switch feedback {
        case .helpful: "shell.assistantFeedback.helpful"
        case .tooLong: "shell.assistantFeedback.tooLong"
        case .inaccurate: "shell.assistantFeedback.inaccurate"
        case .wrongFile: "shell.assistantFeedback.wrongFile"
        }
    }

    var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
            if turn.feedback != nil {
                appearance.text("shell.assistantFeedback.thanks")
                    .typeStyle(Tokens.TextStyle.caption)
                    .foregroundStyle(appearance.color(surface.ink.tertiary))
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step4))
            } else if asking {
                ForEach(Feedback.reasons, id: \.self) { reason in
                    TextButton(label: appearance.text(Self.key(reason)), kind: surface.button, size: .compact) { rate(reason) }
                }
            } else {
                symbol(.thumbUp, help: Self.key(.helpful)) { rate(.helpful) }
                symbol(.thumbDown, help: "shell.assistantFeedback.notHelpful") { asking = true }
            }
            symbol(copied ? .tick : .copy, help: copied ? "shell.assistantFeedback.copied" : "shell.assistantFeedback.copy", action: copy)
            if last {
                symbol(.retry, help: "shell.assistantFeedback.rephrase") { session?.rephraseAssistant() }
            }
        }
        .animation(appearance.ease(Tokens.Duration.toggle), value: asking)
    }

    private func symbol(_ glyph: Icon, help: String, action: @escaping () -> Void) -> some View {
        SymbolButton(help: appearance.string(help), glyph: glyph, side: Tokens.Spacing.step24, glyphSize: SheetValues.smallIcon, tone: surface.ink.tertiary,
                     hoverTone: surface.ink.primary, ringed: false, hover: .fill, hoverFill: surface.hot, pressed: false, action: action)
    }

    private func rate(_ feedback: Feedback) {
        asking = false
        session?.rateAnswer(turn, feedback)
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ProseEngine.plain(turn.text), forType: .string)
        copied = true
    }
}

struct AssistantSteps: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let steps: [TurnStep]
    let running: Bool
    @State private var open = false

    private var summary: String {
        let failed = steps.filter(\.failed).count
        var parts = [appearance.count(running ? "shell.assistantSteps.running" : "shell.assistantSteps.done", steps.count)]
        if failed > 0 { parts.append(appearance.count("shell.assistantSteps.failed", failed)) }
        let topics = StepEngine.topics(steps)
        if !topics.isEmpty {
            let shown = topics.prefix(Tokens.Count.stepTopics).joined(separator: ", ")
            parts.append(topics.count > Tokens.Count.stepTopics ? shown + " \u{2026}" : shown)
        }
        return parts.joined(separator: " \u{00B7} ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
            Disclosure(open: open, help: appearance.string(open ? "shell.assistantSteps.hide" : "shell.assistantSteps.show")) {
                Text(verbatim: summary)
                    .typeStyle(Tokens.TextStyle.caption)
                    .foregroundStyle(appearance.color(steps.contains(where: \.failed) ? surface.ink.primary : surface.ink.tertiary))
                    .lineLimit(1)
                    .truncationMode(.tail)
            } action: {
                open.toggle()
            }
            if open {
                VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { _, step in
                        AssistantActivity(label: step.label, failed: step.failed)
                    }
                }
            }
        }
        .animation(appearance.ease(Tokens.Duration.chevron), value: open)
    }
}

struct AssistantSources: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let sources: [WebSource]

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
            appearance.text("shell.assistantSources.title")
            ForEach(sources, id: \.url) { source in
                if let url = URL(string: source.url) {
                    Link(destination: url) {
                        Text(verbatim: source.title.isEmpty ? source.host : "\(source.title) \u{00B7} \(source.host)")
                            .underline()
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .help(source.url)
                }
            }
        }
        .typeStyle(Tokens.TextStyle.caption)
        .foregroundStyle(appearance.color(surface.ink.tertiary))
    }
}

struct AssistantAttachment: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let name: String
    var onRemove: (() -> Void)?

    var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Glyph(.doc)
                .accessibilityHidden(true)
            Text(verbatim: name)
                .lineLimit(1)
                .truncationMode(.tail)
            if let onRemove {
                SymbolButton(help: appearance.string("shell.chipRemove.assistant.tooltip"), glyph: .close, side: Tokens.Spacing.step20,
                             glyphSize: SheetValues.smallIcon, tone: nil, hoverTone: nil, ringed: false, hover: .fill, hoverFill: surface.hot,
                             pressed: false, action: onRemove)
            }
        }
        .padding(.leading, CGFloat(Tokens.Spacing.step8))
        .padding(.trailing, CGFloat(onRemove == nil ? Tokens.Spacing.step12 : Tokens.Spacing.step4))
        .frame(height: CGFloat(Tokens.Spacing.step28))
        .background(Capsule().fill(appearance.color(surface.field)))
        .help(Text(verbatim: name))
    }
}

struct AssistantCard: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let kindKey: String
    let title: String
    let line: String?
    var addressed = false

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
            appearance.text(kindKey)
                .typeStyle(Tokens.TextStyle.caption)
                .foregroundStyle(appearance.color(surface.ink.tertiary))
            Text(verbatim: title)
                .typeStyle(Tokens.TextStyle.bodyEmphasis)
                .fixedSize(horizontal: false, vertical: true)
            if let line {
                Text(verbatim: addressed ? appearance.format("mail.row.to", line) : line)
                    .typeStyle(Tokens.TextStyle.caption)
                    .foregroundStyle(appearance.color(surface.ink.tertiary))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, CGFloat(Tokens.Spacing.step8))
        .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).fill(appearance.color(surface.field)))
    }
}

extension AssistantCard {
    init(draft: DraftSummary) {
        self.init(kindKey: Self.kindKey(draft.kind), title: draft.title, line: draft.line, addressed: draft.kind == .mail)
    }

    private static func kindKey(_ kind: DraftSummary.Kind) -> String {
        switch kind {
        case .mail: "shell.assistantCard.kind.mail"
        case .contact: "shell.assistantCard.kind.contact"
        case .task: "shell.assistantCard.kind.task"
        case .appointment: "shell.assistantCard.kind.appointment"
        case .cart: "shell.assistantCard.kind.cart"
        case .file: "shell.assistantCard.kind.file"
        case .calendar: "shell.assistantCard.kind.calendar"
        }
    }
}

struct AssistantInput: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    @Bindable var conversation: ChatState
    let off: Bool
    let files: Bool
    let attach: () -> Void
    let send: () -> Void
    let close: () -> Void
    @FocusState private var focused: Bool

    private var ready: Bool { !off && conversation.canSend }

    var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
            SymbolButton(help: appearance.string(files ? "mail.action.attachFile" : "shell.symbolButton.assistantAttachOff.tooltip"),
                         glyph: .attach, disabled: !files, tone: nil, hoverTone: nil, ringed: false, hover: .fill, hoverFill: surface.hot, pressed: false,
                         action: attach)
            ZStack(alignment: .leading) {
                if conversation.draft.isEmpty {
                    appearance.text("shell.assistantInput.field")
                        .lineLimit(1)
                        .opacity(SheetValues.placeholderOpacity)
                        .allowsHitTesting(false)
                }
                TextField("", text: $conversation.draft)
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .disabled(off)
                    .onSubmit {
                        if conversation.mentioning != nil, let first = conversation.suggestions.first {
                            conversation.mention(first)
                        } else {
                            send()
                        }
                    }
                    .onKeyPress(.escape) {
                        close()
                        return .handled
                    }
                    .accessibilityLabel(appearance.text("shell.assistantInput.field"))
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step4))
            .frame(maxWidth: .infinity)
            if conversation.busy {
                SymbolButton(help: appearance.string("shell.assistantInput.stop"), glyph: .stop, disabled: false, dimmed: false,
                             tone: surface.sendTone, hoverTone: nil, ringed: false, plate: surface.ink.primary, hover: .none,
                             pressed: false) { conversation.stop() }
            } else {
                SymbolButton(help: appearance.string("mail.action.send"), glyph: .send, disabled: !ready, dimmed: false,
                             tone: ready ? surface.sendTone : surface.ink.tertiary, hoverTone: nil,
                             ringed: false, plate: ready ? surface.ink.primary : nil, hover: .none,
                             pressed: false, action: send)
            }
        }
        .padding(.leading, CGFloat(Tokens.Spacing.step4))
        .padding(.trailing, CGFloat(Tokens.Spacing.step8))
        .frame(height: CGFloat(Tokens.Spacing.step40))
        .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).fill(appearance.color(surface.field)))
        .opacity(off ? Tokens.Opacity.disabled : 1)
        .eventMonitor(.keyDown, active: focused && files) { sample in
            guard sample.event.modifierFlags.contains(.command), sample.event.charactersIgnoringModifiers == "v",
                  let drops = AssistantDrop.pasted() else { return false }
            Task { await conversation.attach(drops) }
            return true
        }
        .task {
            try? await Task.sleep(for: .seconds(Tokens.Duration.toggle))
            focused = true
        }
    }
}

struct AssistantMessage: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let turn: ChatTurn
    var last = false
    let retry: () -> Void
    let decide: (StockChange, ProposalDecision) -> Void
    let settle: (Proposal, ProposalDecision) -> Void
    var ask: (String) -> Void = { _ in }

    private var user: Bool { turn.kind == .user }

    var body: some View {
        VStack(alignment: user ? .trailing : .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
            if !turn.blocks.isEmpty {
                blocks
            }
            if last && turn.kind == .assistant && !proposals.isEmpty {
                ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step8)) {
                    ForEach(proposals, id: \.self) { proposal in
                        TextButton(label: Text(verbatim: proposal), kind: surface.button, truncates: true) { ask(proposal) }
                            .help(Text(verbatim: proposal))
                    }
                }
                .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if turn.kind == .streaming {
                HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                    if let running { AgentPill(label: Text(verbatim: running)) }
                    TextShimmer(text: running.map { Text(verbatim: $0) } ?? appearance.text("shell.assistantMessage.thinking"), ink: surface.ink)
                }
                .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
            }
            if turn.kind == .assistant {
                AssistantFeedback(turn: turn, last: last)
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
            }
            if turn.kind == .failed {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                        appearance.text("shell.assistantMessage.failed")
                            .fixedSize()
                        retryButton
                    }
                    VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                        appearance.text("shell.assistantMessage.failed")
                            .fixedSize(horizontal: false, vertical: true)
                        retryButton
                    }
                }
                .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
            }
        }
        .frame(maxWidth: .infinity, alignment: user ? .trailing : .leading)
        .padding(.leading, user ? CGFloat(Tokens.Spacing.step28) : 0)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(appearance.text(user ? "shell.assistantMessage.user" : "shell.assistantMessage.assistant"))
    }

    private var retryButton: some View {
        TextButton(label: appearance.text("mail.list.failed.act"), kind: surface.button, action: retry)
    }

    private var running: String? {
        guard case .running(let label) = turn.blocks.last else { return nil }
        return label
    }

    private var proposals: [String] {
        turn.blocks.flatMap { block -> [String] in
            if case .text(let value) = block { return ProseEngine.read(value).proposals }
            return []
        }
    }

    private var blocks: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
            ForEach(Array(StepEngine.pieces(turn.blocks).enumerated()), id: \.offset) { _, part in
                switch part {
                case .steps(let steps): AssistantSteps(steps: steps, running: turn.kind == .streaming)
                case .block(let block): piece(block)
                }
            }
            let files = turn.blocks.compactMap { block -> AnswerFile? in if case .answerFile(let file) = block { file } else { nil } }
            if !files.isEmpty { AssistantFiles(files: files) }
        }
        .padding(.vertical, user ? CGFloat(Tokens.Spacing.step8) : 0)
        .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
        .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).fill(user ? appearance.color(surface.field) : Color.clear))
    }

    @ViewBuilder
    private func piece(_ block: TurnBlock) -> some View {
        switch block {
        case .activity(let label, let failed):
            AssistantActivity(label: label, failed: failed)
        case .text(let value):
            if user {
                Text(verbatim: value)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ProseColumn(prose: ProseEngine.read(value), ink: surface.ink, field: surface.field)
            }
        case .draft(let draft):
            AssistantCard(draft: draft)
        case .estimate(let minNet, let maxNet, let midNet, let confidence, let evidenceCount):
            AssistantCard(kindKey: "shell.assistantCard.kind.estimate",
                          title: appearance.format("shell.assistantCard.estimateMid", amount(midNet)),
                          line: appearance.format("shell.assistantCard.estimateFacts", amount(minNet), amount(maxNet),
                                                  confidence.formatted(.percent.precision(.fractionLength(0)).locale(appearance.locale)),
                                                  String(evidenceCount)))
        case .breakdown(let lines):
            AssistantCard(kindKey: "shell.assistantCard.kind.estimate",
                          title: appearance.format("shell.assistantCard.breakdownLines", String(lines)), line: nil)
        case .file(let name):
            AssistantAttachment(name: name)
        case .stockChange(let change):
            StockChangeCard(change: change, decide: decide)
        case .proposal(let proposal):
            ProposalCard(proposal: proposal, settle: settle)
        case .running:
            EmptyView()
        case .handout(let handout):
            HandoutCard(handout: handout)
        case .unreadable:
            appearance.text("shell.assistantCard.unreadable")
                .foregroundStyle(appearance.color(surface.ink.tertiary))
        case .sources(let sources):
            AssistantSources(sources: sources)
        case .answerFile:
            EmptyView()
        }
    }

    private func amount(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0)))
    }
}

struct AssistantScope: View {
    @Environment(\.appearance) private var appearance
    let open: () -> Void
    let fresh: () -> Void

    var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            TextButton(label: appearance.text("shell.assistantScope.open"), kind: .inverse, size: .compact, action: open) {
                Glyph(.expand, size: SheetValues.smallIcon)
            }
            Spacer(minLength: 0)
            SymbolButton(help: appearance.string("shell.symbolButton.assistantNew.tooltip"), glyph: .compose, tone: nil, hoverTone: nil, ringed: false,
                         hover: .fill, hoverFill: \.inverseHot, pressed: false, action: fresh)
        }
        .typeStyle(Tokens.TextStyle.caption)
        .foregroundStyle(appearance.color(\.onInverseTertiary))
        .padding(.leading, CGFloat(Tokens.Spacing.step4))
        .padding(.trailing, CGFloat(Tokens.Spacing.step4))
        .frame(height: CGFloat(Tokens.Spacing.step28))
    }
}

struct AssistantThread: View {
    let turns: [ChatTurn]
    let room: CGFloat
    let retry: () -> Void
    let decide: (StockChange, ProposalDecision) -> Void
    let settle: (Proposal, ProposalDecision) -> Void
    let ask: (String) -> Void
    @State private var height = CGFloat.zero

    var body: some View {
        ScrollView(.vertical) {
            VStack(spacing: CGFloat(Tokens.Spacing.step12)) {
                ForEach(turns) { turn in
                    AssistantMessage(turn: turn, last: turn.id == turns.last?.id, retry: retry, decide: decide, settle: settle, ask: ask)
                }
            }
            .padding(.vertical, CGFloat(Tokens.Spacing.step4))
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollIndicators(.never)
        .defaultScrollAnchor(.bottom)
        .defaultScrollAnchor(.bottom, for: .sizeChanges)
        .frame(height: min(height, max(0, room)))
    }
}

struct AssistantToast: View {
    @Environment(\.appearance) private var appearance
    let conversation: ChatState

    var body: some View {
        if let note = conversation.note {
            switch note {
            case .deleted(let title):
                ToastView(message: Text(verbatim: appearance.format("shell.assistantThread.deleted", title)), undoLabel: appearance.text("mail.toast.undo"),
                          onUndo: conversation.undo, onDismiss: conversation.dismiss)
                    .id(conversation.noteSerial)
            case .rejected(let failure):
                ToastView(message: Text(verbatim: message(failure)), failed: true, onDismiss: conversation.dismiss)
                    .id(conversation.noteSerial)
            case .privacyUnreadable:
                ToastView(message: appearance.text("assistant.failure.generic"), failed: true, onDismiss: conversation.dismiss)
                    .id(conversation.noteSerial)
            }
        }
    }

    private func message(_ failure: AttachmentFailure) -> String {
        switch failure {
        case .unsupported(let name): appearance.format("shell.assistantAttachment.unsupported", name)
        case .tooLarge(let name): appearance.format("shell.assistantAttachment.tooLarge", name)
        case .unreadable(let name): appearance.format("shell.assistantAttachment.unreadable", name)
        }
    }
}

struct ThinkingOrb: View {
    @Environment(\.appearance) private var appearance
    let size: Double
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation(paused: appearance.still)) { context in
            orb(elapsed: appearance.still ? 0 : context.date.timeIntervalSince(start))
        }
    }

    private func orb(elapsed: Double) -> some View {
        let side = CGFloat(size)
        let spot = side * CGFloat(SheetValues.orbSpot)
        let orbits = [Tokens.Duration.orbOrbitFirst, Tokens.Duration.orbOrbitSecond, Tokens.Duration.orbOrbitThird]
        let colors = [appearance.mood(\.coral), appearance.mood(\.apricot), appearance.mood(\.rose)]
        let reach = appearance.still ? 0 : Double(spot) * SheetValues.orbOrbit
        return ZStack {
            appearance.color(\.orb)
            ForEach(0..<SheetValues.orbCount, id: \.self) { index in
                let direction: Double = index == 1 ? -1 : 1
                let angle = 2 * Double.pi * elapsed / orbits[index] * direction
                Circle()
                    .fill(colors[index])
                    .frame(width: spot, height: spot)
                    .blur(radius: CGFloat(Tokens.Size.orbGlowBlur))
                    .blendMode(.screen)
                    .offset(x: CGFloat(cos(angle) * reach), y: CGFloat(sin(angle) * reach))
            }
            RadialGradient(
                colors: [appearance.color(\.orbGloss), appearance.color(\.orbGloss).opacity(0)],
                center: UnitPoint(x: SheetValues.orbGlossX, y: SheetValues.orbGlossY),
                startRadius: 0,
                endRadius: glossRadius(side)
            )
        }
        .compositingGroup()
        .frame(width: side, height: side)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(appearance.color(\.orbRim), lineWidth: CGFloat(Tokens.Size.hairline)))
    }

    private func glossRadius(_ side: CGFloat) -> CGFloat {
        let rx = 2.0.squareRoot() * max(SheetValues.orbGlossX, 1 - SheetValues.orbGlossX)
        let ry = 2.0.squareRoot() * max(SheetValues.orbGlossY, 1 - SheetValues.orbGlossY)
        return side * CGFloat(SheetValues.orbGlossStop * (rx + ry) / 2)
    }
}

struct StockChangeCard: View {
    @Environment(\.appearance) private var appearance
    let change: StockChange
    let decide: (StockChange, ProposalDecision) -> Void

    var body: some View {
        DecisionCard(kindKey: "shell.assistantCard.kind.stock", title: change.title,
                     pending: change.sourceHost.map { appearance.format("shell.assistantCard.stockSource", $0) }, state: change.state,
                     outcome: change.outcome, decide: { decide(change, $0) }) {
            EmptyView()
        }
    }
}

struct HandoutCard: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let handout: Handout
    @State private var note: Note?

    private enum Note {
        case copied
        case saved(HandoutSave)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
            AssistantCard(kindKey: "shell.assistantCard.kind.handout",
                          title: appearance.format("shell.assistantCard.handoutTitle", handout.title, handout.order), line: line)
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                TextButton(label: appearance.text("shell.assistantCard.handoutCopy"), kind: surface.primary, plate: surface.primaryPlate, action: copy)
                TextButton(label: appearance.text("shell.assistantCard.handoutSave"), kind: surface.button, action: save)
            }
        }
    }

    private var line: String? {
        switch note {
        case .copied: appearance.string("shell.assistantCard.handoutCopied")
        case .saved(.saved(let name)): appearance.format("shell.assistantCard.handoutSaved", name)
        case .saved(.kept(let name)): appearance.format("shell.assistantCard.handoutKept", name)
        case .saved(.failed): appearance.string("shell.assistantCard.handoutUnsaved")
        case nil: handout.target.isEmpty ? nil : appearance.format("shell.assistantCard.handoutTarget", handout.target)
        }
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(handout.text, forType: .string)
        note = .copied
    }

    private func save() {
        note = .saved(HandoutStore(folder: EarthFolderStore.room(HandoutStore.room)).save(handout))
    }
}
