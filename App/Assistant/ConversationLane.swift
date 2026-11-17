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

    private var chat: ChatState { session.conversation }

    private var desk: DeskState { session.desk }

    private var title: String {
        chat.current?.title ?? appearance.string("assistant.area.new")
    }

    var body: some View {
        VStack(spacing: 0) {
            head
            content
            composer
        }
        .typeStyle(Tokens.TextStyle.body)
        .foregroundStyle(appearance.color(\.ink))
        .environment(\.assistantSurface, .lane)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .assistantDrop(chat, open: session.assistantFiles && !session.assistantOff)
        .onAppear { chat.load() }
    }

    private var head: some View {
        LaneHead(scrolled: scrolled, lane: .center, fold: LaneFold(desk: desk, lane: .center, name: title)) {
            HeaderTitle(text: appearance.text("assistant.area.claude"),
                        detail: appearance.text(chat.busy ? "assistant.area.working" : "assistant.area.ready"),
                        help: Text(verbatim: "\(title) \u{00B7} \(AudienceDeck.help(chat.audience, appearance: appearance))"))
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
            ContentPlaceholder(kind: .empty, title: appearance.text("assistant.area.new"),
                               text: Text(verbatim: appearance.format("assistant.area.start", AudienceDeck.name(chat.audience, appearance: appearance)))) {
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
            .defaultScrollAnchor(.bottom)
            .defaultScrollAnchor(.bottom, for: .sizeChanges)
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
