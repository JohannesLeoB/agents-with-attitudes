import AppKit
import Chrome
import Core
import Design
import Hub
import Mail
import SwiftUI

struct AccountDeck: View {
    let session: AppSession
    @Environment(\.appearance) private var appearance

    private var inbox: InboxState { session.inbox }

    private var settings: SettingsState { session.settings }

    private var current: Connector? { inbox.selectedAccount }

    private var others: [Connector] { inbox.accounts.filter { $0.id != inbox.selectedConnector } }

    var body: some View {
        CardDeck(entries: others.map(entry), busy: session.mailboxSwitching, help: toggleHelp, menu: menu, pick: pick) { named in
            DeckHead(glyph: .compose, label: appearance.text("mail.action.compose"), meta: current.map { $0.shownName(settings.display($0.id), appearance: appearance) },
                     named: named, shortcut: KeyboardShortcut("n", modifiers: .command)) { inbox.compose() }
                .disabled(current == nil)
        } glyph: { open in
            StackGlyph(open: open, flap: true)
        }
    }

    private func entry(_ account: Connector) -> DeckEntry {
        let name = account.shownName(settings.display(account.id), appearance: appearance)
        let failure: Hint? = if case .failed(let hint) = account.state { hint } else { nil }
        return DeckEntry(id: account.id, mark: .text(Initials.from(name)), name: name, help: account.account,
                         alert: failure != nil || inbox.hasUnread(account.id),
                         alertHint: failure.map { appearance.string($0.text) } ?? appearance.string("mail.row.unread"),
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

@MainActor
enum MailboxMenu {
    static func entries(for account: Connector, current: MailboxDisplay, appearance: Appearance,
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
}

extension Connector {
    func shownTitle(_ appearance: Appearance) -> String {
        appearance.string(title).trimmingCharacters(in: .whitespaces)
    }

    func shownName(_ display: MailboxDisplay, appearance: Appearance) -> String {
        display.text(title: shownTitle(appearance), account: account)
    }
}
