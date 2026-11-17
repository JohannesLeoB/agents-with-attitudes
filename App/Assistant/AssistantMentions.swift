import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

enum MentionGlyph {
    static func of(_ kind: Mention.Kind) -> Icon {
        switch kind {
        case .project: .folder
        case .customer: .building
        case .contact: .person
        case .item: .tag
        case .mail: .envelope
        case .file: .doc
        case .dataset: .grid
        case .note: .docText
        }
    }
}

struct AssistantMentions: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let session: AppSession

    private var chat: ChatState { session.conversation }

    var body: some View {
        let query = chat.mentioning
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
            if query != nil, !chat.suggestions.isEmpty {
                VStack(spacing: 0) {
                    ForEach(chat.suggestions.prefix(Tokens.Count.mentionSuggestions)) { mention in
                        MentionSuggestion(mention: mention, first: mention.id == chat.suggestions.first?.id) { chat.mention(mention) }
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
}

private struct MentionSuggestion: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let mention: Mention
    let first: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                Glyph.small(MentionGlyph.of(mention.kind))
                    .foregroundStyle(appearance.color(surface.ink.tertiary))
                Text(verbatim: mention.name)
                    .foregroundStyle(appearance.color(surface.ink.primary))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
                Text(verbatim: mention.detail.isEmpty ? appearance.string(mention.kind.key) : mention.detail)
                    .typeStyle(Tokens.TextStyle.caption)
                    .foregroundStyle(appearance.color(surface.ink.tertiary))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
            .frame(height: Raster.row)
            .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
                .fill(hovering || first ? appearance.color(surface.hot) : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
