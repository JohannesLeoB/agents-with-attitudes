import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct AssistantMentions: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let session: AppSession

    private var chat: ChatState { session.chat }

    var body: some View {
        let query = chat.mentioning
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
            if query != nil, !chat.suggestions.isEmpty {
                VStack(spacing: 0) {
                    ForEach(chat.suggestions.prefix(Tokens.Count.suggestionsWhileTyping)) { mention in
                        MenuRow(row: row(mention), highlighted: mention.id == chat.suggestions.first?.id, inverted: surface == .panel)
                    }
                }
                .padding(CGFloat(Tokens.Spacing.step4))
                .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).fill(appearance.color(surface.field)))
            }
            if !chat.mentions.isEmpty {
                ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step4)) {
                    ForEach(chat.mentions) { mention in
                        MentionChip(glyph: MentionGlyph.of(mention.kind), name: mention.name, detail: mention.detail, inverted: surface == .panel,
                                    removeHelp: appearance.string("assistant.mention.remove")) { chat.unmention(mention.id) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .task(id: query) {
            guard let query else { return }
            let hits = await session.mentionHits(query)
            guard !Task.isCancelled else { return }
            chat.suggest(hits, for: query)
        }
    }

    private func row(_ mention: Mention) -> MenuItem {
        MenuItem(id: mention.id, label: Text(verbatim: mention.name),
                 meta: Text(verbatim: mention.detail.isEmpty ? appearance.string(mention.kind.key) : mention.detail),
                 glyph: MentionGlyph.of(mention.kind)) { chat.mention(mention) }
    }
}
