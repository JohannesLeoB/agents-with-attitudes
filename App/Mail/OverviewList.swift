import AppKit
import Chrome
import Core
import Design
import Mail
import Shell
import SwiftUI

struct OverviewList: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession

    private var inbox: InboxState { session.inbox }

    private var entries: [(entry: OverviewEntry, ref: CardRef)] {
        inbox.stackOrder.compactMap { ref in
            switch ref {
            case .message(let id):
                guard let card = inbox.card(id) else { return nil }
                let party = inbox.party(card.summary)
                let name = party.name.isEmpty ? party.address : party.name
                let initials = PersonName.initials(party.name)
                let entry = OverviewEntry(id: ref.id, mark: initials.isEmpty ? .icon(.person) : .text(initials), headline: Text(verbatim: name),
                                          headlineTruncation: party.name.isEmpty ? .middle : .tail,
                                          meta: MessageDate.text(DateLabel.of(card.summary.receivedAt, now: inbox.now), draft: false, appearance: appearance),
                                          highlighted: !card.summary.flags.contains(.seen), body: card.summary.subject,
                                          preview: inbox.preview(card.summary), current: inbox.frontRef == ref, close: { inbox.close(id) },
                                          commands: session.overviewCommands(id, appearance: appearance), choose: { choose(ref) })
                return (entry, ref)
            case .draft(let id):
                guard let card = inbox.draft(id) else { return nil }
                let first = card.addressees.first
                let entry = OverviewEntry(id: ref.id, mark: .icon(.compose),
                                          headline: first.map { Text(verbatim: appearance.format("shell.action.to", $0.label)) } ?? appearance.text("mail.row.newMessage"),
                                          meta: appearance.text("mail.date.draft"), highlighted: false,
                                          body: card.draft.subject.isEmpty ? appearance.string("mail.draft.noSubject") : card.draft.subject,
                                          preview: card.draft.body, current: inbox.frontRef == ref,
                                          close: { Task { await inbox.closeDraft(id) } }, choose: { choose(ref) })
                return (entry, ref)
            }
        }
    }

    var body: some View {
        let items = entries
        OverviewGrid(entries: items.map(\.entry), size: .medium, hot: inbox.overview.hot?.id,
                     aim: { id in inbox.aimOverview(id.flatMap { id in items.first { $0.entry.id == id }?.ref }) })
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(appearance.color(\.lane))
    }

    private func choose(_ ref: CardRef) {
        inbox.bring(ref)
        inbox.openOverview(false)
    }
}

struct MessageTiles: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession
    @Binding var window: Int

    private var inbox: InboxState { session.inbox }

    var body: some View {
        let listed = inbox.rowWindow(limit: window + 1)
        OverviewGrid(entries: entries(of: listed.items.prefix(window)), size: .medium, hot: inbox.tileHot, entrance: false, hover: .lift,
                     aim: { inbox.aimTile($0) }, more: { more(total: listed.total) })
    }

    private func more(total: Int) {
        inbox.extend(&window, total: total)
    }

    private func entries(of rows: ArraySlice<RowPresentation>) -> [OverviewEntry] {
        rows.map { row in
            OverviewEntry(id: row.id, mark: row.initials.isEmpty ? .icon(.person) : .text(row.initials),
                          headline: row.title(appearance), headlineTruncation: row.unnamed ? .middle : .tail,
                          meta: MessageDate.text(row.date, draft: row.draft, appearance: appearance), highlighted: row.unread,
                          body: row.tileSubject(appearance), preview: row.preview ?? (row.outbox == nil ? appearance.string("mail.row.noText") : ""),
                          current: row.selected, commands: row.draft ? [] : session.overviewCommands(row.id, appearance: appearance),
                          choose: { if row.draft { Task { await inbox.editDraft(row.id) } } else { Task { await inbox.open(row.id) } } })
        }
    }

}

extension AppSession {
    func overviewCommands(_ id: String, appearance: Appearance) -> [OverviewCommand] {
        [OverviewCommand(id: Action.reply.rawValue, help: appearance.string(Action.reply.key), icon: .reply, tone: \.inkSecondary) {
            self.perform(.reply, message: id)
        },
         OverviewCommand(id: Action.archive.rawValue, help: appearance.string(Action.archive.key), icon: .archive, tone: \.inkSecondary) {
            self.perform(.archive, message: id)
        },
         OverviewCommand(id: Action.trash.rawValue, help: appearance.string(Action.trash.key), icon: .trash, tone: \.signal) {
            self.perform(.trash, message: id)
        }].filter { (inbox.offersArchive || $0.id != Action.archive.rawValue) && (!inbox.inTrash(id) || $0.id != Action.trash.rawValue) }
    }
}
