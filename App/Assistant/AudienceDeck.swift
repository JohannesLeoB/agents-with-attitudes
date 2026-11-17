import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct AudienceDeck: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession

    private var chat: ChatState { session.conversation }

    private var others: [ConversationAudience] { session.audiences.filter { $0 != chat.audience } }

    var body: some View {
        CardDeck(entries: others.map(entry), help: help, pick: pick) { named in
            DeckHead(glyph: .compose, label: appearance.text("assistant.area.new"), meta: Self.name(chat.audience, appearance: appearance),
                     named: named, shortcut: KeyboardShortcut("n", modifiers: .command)) {
                chat.startNew()
                session.desk.unfold(.center)
            }
        } glyph: { open in
            StackGlyph(open: open, flap: false)
        }
        .task {
            let projects = session.assembly.projects
            if projects.projects.isEmpty { await projects.reload() }
        }
    }

    private func entry(_ audience: ConversationAudience) -> DeckEntry {
        let name = Self.name(audience, appearance: appearance)
        return DeckEntry(id: audience.id, mark: Self.mark(audience), name: name, help: Self.help(audience, appearance: appearance),
                         alert: false, alertHint: "", menuTitle: name)
    }

    private func help(_ open: Bool, _ waiting: [DeckEntry]) -> String {
        appearance.string(open ? "assistant.area.deck.hide" : "assistant.area.deck.show")
    }

    private func pick(_ entry: DeckEntry) {
        guard let audience = others.first(where: { $0.id == entry.id }) else { return }
        chat.startNew(for: audience)
        session.desk.unfold(.center)
    }

    static func name(_ audience: ConversationAudience, appearance: Appearance) -> String {
        audience.kind == .general ? appearance.string("assistant.area.audience.general") : audience.name
    }

    static func help(_ audience: ConversationAudience, appearance: Appearance) -> String {
        switch audience.kind {
        case .general: appearance.string("assistant.area.audience.general.help")
        case .project: appearance.format("assistant.area.audience.project", audience.name)
        case .dataset: appearance.format("assistant.area.audience.dataset", audience.name)
        }
    }

    static func mark(_ audience: ConversationAudience) -> MarkFace {
        guard audience.kind != .general else { return .icon(.people) }
        let initials = Initials.from(audience.name)
        return initials.isEmpty ? .icon(audience.kind == .project ? .folder : .grid) : .text(initials)
    }
}
