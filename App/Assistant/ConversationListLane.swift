import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct ConversationListLane: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession
    @State private var scrolled = false
    @State private var searching = false

    private var chat: ChatState { session.chat }

    private var desk: DeskState { session.desk }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                head
                if chat.unreadableConversations > 0 {
                    BlockNote(text: Text(verbatim: appearance.count("assistant.area.unreadable", chat.unreadableConversations)))
                        .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
                        .padding(.vertical, CGFloat(Tokens.Spacing.step8))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                content
            }
            .readsScrollEdge($scrolled)
            .frame(maxHeight: .infinity, alignment: .top)
            CardDeck(entries: [], help: { _, _ in "" }, pick: { _ in }) { named in
                DeckHead(glyph: .compose, label: appearance.text("assistant.area.new"), meta: nil, named: named,
                         shortcut: KeyboardShortcut("n", modifiers: .command)) {
                    chat.startNew()
                    desk.unfold(.center)
                }
            } glyph: { open in
                StackGlyph(open: open, flap: false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear { chat.load() }
    }

    private var head: some View {
        LaneHead(scrolled: scrolled, search: search,
                 fold: LaneFold(desk: desk, lane: .leading, name: appearance.string("area.assistant"))) {
            HeaderTitle(text: appearance.text("area.assistant"), count: chat.conversations.isEmpty ? nil : Format.number(chat.conversations.count))
        }
    }

    private var search: HeadSearch {
        @Bindable var chat = chat
        return HeadSearch(query: $chat.query, active: searching, placeholder: appearance.text("assistant.area.search.placeholder"),
                          labelKey: "assistant.area.search",
                          toggle: {
                              searching.toggle()
                              if !searching { chat.query = "" }
                          },
                          submit: {
                              if let first = ConversationGroupEngine.groups(chat.found).first?.conversations.first { open(first) }
                          })
    }

    @ViewBuilder
    private var content: some View {
        let found = chat.found
        if found.isEmpty {
            ContentPlaceholder(kind: chat.conversations.isEmpty ? .empty : .noResults,
                               text: appearance.text(chat.conversations.isEmpty ? "assistant.area.empty" : "assistant.area.noResults")) {
                Glyph(chat.conversations.isEmpty ? .compose : .search)
            } action: {
                EmptyView()
            }
        } else {
            let groups = ConversationGroupEngine.groups(found)
            let lasts = Set(groups.compactMap { $0.conversations.last?.id })
            RowsOrTiles(groups: groups.map(rowsGroup), layout: .rows) { conversation in
                ConversationRow(session: session, conversation: conversation, separated: !lasts.contains(conversation.id)) { open(conversation) }
            } tile: { _ in
                EmptyView()
            }
        }
    }

    private func rowsGroup(_ group: ConversationGroup) -> RowsGroup<Conversation> {
        let label: Text = switch group.kind {
        case .pinned: appearance.text("assistant.area.group.pinned")
        case .today: appearance.text("assistant.area.group.today")
        case .yesterday: appearance.text("assistant.area.group.yesterday")
        case .earlier: appearance.text("assistant.area.group.earlier")
        }
        return RowsGroup(id: group.id, label: label, items: group.conversations)
    }

    private func open(_ conversation: Conversation) {
        chat.open(conversation.id)
        desk.unfold(.center)
    }
}
