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

    private var chat: ChatState { session.conversation }

    private var desk: DeskState { session.desk }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                head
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
        LaneHead(scrolled: scrolled, lane: .leading, search: search,
                 fold: LaneFold(desk: desk, lane: .leading, name: appearance.string("area.assistant"))) {
            HeaderTitle(text: appearance.text("area.assistant"), count: chat.conversations.isEmpty ? nil : Format.number(chat.conversations.count))
        }
    }

    private var search: HeadSearch {
        @Bindable var chat = chat
        return HeadSearch(query: $chat.query, active: searching, placeholder: appearance.text("assistant.area.search.placeholder"),
                          labelKey: "assistant.area.search", openHelp: appearance.string("assistant.area.search.open"),
                          closeHelp: appearance.string("assistant.area.search.close"),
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

struct ConversationRow: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession
    let conversation: Conversation
    let separated: Bool
    let choose: () -> Void

    private var chat: ChatState { session.conversation }

    var body: some View {
        let selected = conversation.id == chat.currentID
        let tone = InkSet.of(selected)
        let preview = conversation.preview
        RichRow(selected: selected, separated: separated && !selected) {
            Mark(conversation.mentions.first.map { mention in
                let initials = Initials.from(mention.name)
                return initials.isEmpty ? MarkFace.icon(MentionGlyph.of(mention.kind)) : .text(initials)
            } ?? .icon(.people), inverted: selected)
        } title: {
            Text(verbatim: conversation.title)
                .designText(tone.primary, size: Tokens.TextSize.body, weight: .medium)
                .lineLimit(1)
                .truncationMode(.tail)
                .help(Text(verbatim: conversation.title))
        } meta: {
            if conversation.pinned {
                Glyph.small(.pin).foregroundStyle(appearance.color(tone.secondary))
            }
            Text(verbatim: Format.day(conversation.updated, locale: appearance.locale, time: Calendar.current.isDateInToday(conversation.updated)))
                .designText(tone.tertiary, size: Tokens.TextSize.small)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        } lines: {
            Text(verbatim: preview)
                .designText(tone.secondary, size: Tokens.TextSize.body, weight: .light)
                .lineLimit(1)
                .frame(height: Raster.line, alignment: .leading)
            if !conversation.mentions.isEmpty {
                HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
                    ForEach(conversation.mentions.prefix(Tokens.Count.mentionChipsInRow)) { mention in
                        MentionChip(glyph: MentionGlyph.of(mention.kind), name: mention.name, detail: mention.detail, inverted: selected)
                    }
                    if conversation.mentions.count > Tokens.Count.mentionChipsInRow {
                        Text(verbatim: "+" + Format.number(conversation.mentions.count - Tokens.Count.mentionChipsInRow))
                            .designText(tone.tertiary, size: Tokens.TextSize.small)
                            .fixedSize()
                    }
                }
                .frame(height: Raster.line, alignment: .leading)
            }
        } actions: {
            RowActions {
                RowAction(help: appearance.string(conversation.pinned ? "assistant.area.unpin" : "assistant.area.pin"), glyph: .pin) {
                    chat.pin(conversation.id)
                }
                RowAction(help: appearance.string("assistant.area.delete"), glyph: .trash) { chat.delete(conversation.id) }
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)))
        .onTapGesture(perform: choose)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { choose() }
    }
}
