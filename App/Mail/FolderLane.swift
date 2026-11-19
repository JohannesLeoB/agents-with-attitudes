import Assistant
import Chrome
import Core
import Design
import Hub
import Mail
import Shell
import SwiftUI

struct FolderLane: View {
    let session: AppSession
    @Environment(\.appearance) private var appearance
    @State private var scrolled = false

    private var inbox: InboxState { session.inbox }

    private var desk: DeskState { session.desk }

    private var current: Connector? { inbox.selectedAccount }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                head
                list
            }
            .switchGlass()
            AccountDeck(session: session)
        }
    }

    private var head: some View {
        LaneHead(scrolled: scrolled, lane: .leading, fold: LaneFold(desk: desk, lane: .leading, name: appearance.string("mail.lane.title"))) {
            if let current {
                let display = session.settings.display(current.id)
                HeaderTitle(text: Text(verbatim: current.shownName(display, appearance: appearance)), help: Text(verbatim: current.account),
                            menuTitle: appearance.text("settings.account.show")) {
                    MailboxMenu.entries(for: current, current: display, appearance: appearance) {
                        session.settings.setDisplay($0, for: current.id)
                    }
                }
            } else {
                HeaderTitle(text: appearance.text("mail.lane.title"))
            }
        }
    }

    private var list: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(inbox.folderRows) { row in
                    let live: Bool = switch inbox.listState {
                    case .loading, .notConnected: false
                    default: true
                    }
                    LaneRow(glyph: row.glyph, label: name(row), selected: row.selected,
                            count: live && row.count > 0 ? Format.number(row.count) : nil,
                            countTone: row.selected ? \.onInverseSecondary : row.attention ? \.signal : \.inkTertiary) {
                        Task { await inbox.selectFolder(row.folder.id) }
                    }
                }
                labels
            }
            .padding(.horizontal, Raster.listInset)
            .padding(.vertical, Raster.contentTop)
        }
        .scrollIndicators(.hidden)
        .scrollEdge($scrolled)
    }

    @ViewBuilder
    private var labels: some View {
        let rows = inbox.labelRows
        if !rows.isEmpty {
            if inbox.showsLabelHeading {
                SectionHead(text: appearance.text("mail.lane.labels"))
            }
            ForEach(rows) { row in
                LaneRow(glyph: row.glyph, label: labelName(row, among: rows), selected: row.selected, count: nil) {
                    Task { await inbox.selectFolder(row.folder.id) }
                }
            }
        }
    }

    private func labelName(_ row: FolderEntry, among rows: [FolderEntry]) -> Text {
        let name = Text(verbatim: row.folder.name)
        guard rows.filter({ $0.folder.name == row.folder.name }).count > 1 else { return name }
        let separator: Character = row.folder.id.contains("/") ? "/" : "."
        guard let parent = row.folder.id.split(separator: separator).dropLast().last else { return name }
        var quiet = AttributedString(" \u{00B7} " + parent)
        quiet.foregroundColor = appearance.color(row.selected ? \.onInverseSecondary : \.inkTertiary)
        return Text(AttributedString(row.folder.name) + quiet)
    }

    private func name(_ row: FolderEntry) -> Text {
        row.folder.role == .other ? Text(verbatim: row.folder.name) : appearance.text(row.folder.role.nameKey)
    }
}
