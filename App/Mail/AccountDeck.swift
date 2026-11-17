import AppKit
import Chrome
import Design
import Hub
import Mail
import SwiftUI

struct AccountDeck: View {
    let session: AppSession
    @Environment(\.appearance) private var appearance

    private var inbox: InboxState { session.inbox }

    private var settings: SettingsState { session.settings }

    private var current: Inlet? { inbox.selectedAccount }

    private var others: [Inlet] { inbox.accounts.filter { $0.id != inbox.selectedInlet } }

    var body: some View {
        CardDeck(entries: others.map(entry), busy: session.mailboxSwitching, help: toggleHelp, menu: menu, pick: pick) { named in
            DeckHead(label: appearance.text("mail.action.compose"), meta: current.map { $0.shownName(settings.display($0.id), appearance: appearance) },
                     named: named, shortcut: KeyboardShortcut("n", modifiers: .command)) { inbox.compose() }
                .disabled(current == nil)
        } glyph: { open in
            StackGlyph(open: open, flap: true)
        }
    }

    private func entry(_ account: Inlet) -> DeckEntry {
        DeckEntry(id: account.id, mark: account.mailboxInitials, name: account.shownName(settings.display(account.id), appearance: appearance),
                  help: account.account, alert: inbox.hasUnread(account.id), alertHint: appearance.string("mail.row.unread"),
                  menuTitle: appearance.string("settings.account.show"))
    }

    private func toggleHelp(_ open: Bool, _ waiting: [DeckEntry]) -> String {
        if open { return appearance.string("mail.deck.hide") }
        if waiting.isEmpty { return appearance.string("mail.deck.show") }
        return appearance.format("mail.deck.showUnread", ListFormatter.localizedString(byJoining: waiting.map(\.name)))
    }

    private func menu(_ entry: DeckEntry) -> [MenuEntry] {
        guard let account = others.first(where: { $0.id == entry.id }) else { return [] }
        return MailboxMenu.entries(for: account, current: settings.display(account.id), appearance: appearance) {
            settings.setDisplay($0, for: account.id)
        }
    }

    private func pick(_ entry: DeckEntry) {
        session.switchMailbox(entry.id, appearance: appearance)
    }
}

struct AccountTitle: View {
    @Environment(\.appearance) private var appearance
    let account: Inlet
    let display: MailboxDisplay
    let choose: (MailboxDisplay) -> Void
    @State private var anchor = AnchorBox()

    var body: some View {
        Text(verbatim: account.shownName(display, appearance: appearance))
            .designText(\.ink, size: Tokens.TextSize.body, weight: .medium)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, minHeight: CGFloat(Tokens.Spacing.step28), alignment: .leading)
            .contentShape(Rectangle())
            .help(Text(verbatim: account.account))
            .overlay {
                RightClickOverlay { point in
                    MailboxMenu.show(for: account, current: display, at: point, appearance: appearance, choose: choose)
                }
            }
            .background(AnchorMarker(box: anchor))
            .accessibilityAction(named: appearance.text("settings.account.show")) {
                anchor.showMenu(MailboxMenu.entries(for: account, current: display, appearance: appearance, choose: choose))
            }
    }
}

@MainActor
enum MailboxMenu {
    static func entries(for account: Inlet, current: MailboxDisplay, appearance: Appearance,
                        choose: @escaping (MailboxDisplay) -> Void) -> [MenuEntry] {
        let own = account.shownTitle(appearance)
        return [.head(id: "mailbox.display", label: appearance.text("settings.account.show"))] + MailboxDisplay.allCases.map { option in
            let label: Text
            var meta: Text?
            switch option {
            case .ownName:
                label = own.isEmpty ? appearance.text("settings.account.show.own") : Text(verbatim: own)
                meta = own.isEmpty ? appearance.text("mail.account.show.inSettings") : nil
            case .localPart: label = Text(verbatim: MailboxDisplay.local(account.account))
            case .domain: label = Text(verbatim: MailboxDisplay.domain(account.account))
            }
            return .row(MenuItem(id: option.rawValue, label: label, meta: meta,
                                 check: option == current ? appearance.text("mail.menu.check") : nil) { choose(option) })
        }
    }

    static func show(for account: Inlet, current: MailboxDisplay, at point: NSPoint, appearance: Appearance,
                     choose: @escaping (MailboxDisplay) -> Void) {
        MenuPanel.shared.show(entries: entries(for: account, current: current, appearance: appearance, choose: choose),
                              anchor: .point(point), window: NSApp.keyWindow)
    }
}

extension Inlet {
    func shownTitle(_ appearance: Appearance) -> String {
        appearance.string(title).trimmingCharacters(in: .whitespaces)
    }

    func shownName(_ display: MailboxDisplay, appearance: Appearance) -> String {
        display.text(title: shownTitle(appearance), account: account)
    }
}
