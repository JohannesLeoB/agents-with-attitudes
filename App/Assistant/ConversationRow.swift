import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct ConversationRow: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession
    let conversation: Conversation
    let separated: Bool
    let choose: () -> Void

    private var chat: ChatState { session.chat }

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
