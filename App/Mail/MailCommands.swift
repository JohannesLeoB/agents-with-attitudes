import Mail
import SwiftUI

struct MailCommands: Commands {
    let session: AppSession?
    @FocusedValue(\.mailMenu) private var target
    @FocusedValue(\.openArea) private var focusedArea

    private var open: Bool {
        guard let session else { return false }
        return session.panes[focusedArea ?? session.desk.currentID] is InboxPane
    }

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            if open {
                item(titleKey: "mail.action.compose", shortcut: KeyboardShortcut("n", modifiers: .command), enabled: session?.inbox.selectedConnector != nil) { compose() }
            }
        }
        CommandGroup(replacing: .saveItem) {
            if open {
                item(titleKey: "mail.action.saveDraft", shortcut: KeyboardShortcut("s", modifiers: .command), enabled: allows(.saveDraft)) { target?.perform(.saveDraft) }
                item(titleKey: "mail.action.print", shortcut: KeyboardShortcut("p", modifiers: .command), enabled: allows(.print)) { target?.perform(.print) }
            }
        }
        CommandGroup(after: .textEditing) {
            if open {
                item(titleKey: "mail.search.open", shortcut: KeyboardShortcut("f", modifiers: [.command, .option]), enabled: target != nil) { search() }
            }
        }
        CommandGroup(before: .toolbar) {
            if open {
                let fanned = session?.inbox.overview.open == true
                item(titleKey: fanned ? "mail.action.backToStack" : "mail.action.overview", shortcut: nil,
                     enabled: allows(fanned ? .backToStack : .overview)) { target?.perform(fanned ? .backToStack : .overview) }
                item(titleKey: "settings.action.foldColumn", shortcut: nil, enabled: allows(.foldColumn)) { target?.perform(.foldColumn) }
                Toggle(isOn: unreadOnly) { Text(LocalizedStringKey("mail.filter.unread")) }
                    .keyboardShortcut("l", modifiers: .command)
                    .disabled(locked)
            }
        }
        if open {
            CommandMenu(LocalizedStringKey("mail.lane.title")) {
                item(titleKey: "shell.menu.fetchAll", shortcut: KeyboardShortcut("n", modifiers: [.command, .shift]), enabled: session?.syncing == false) { fetch() }
                Divider()
                item(titleKey: "mail.action.archive", shortcut: KeyboardShortcut("a", modifiers: [.command, .control]), enabled: allows(.archive)) { target?.perform(.archive) }
                item(titleKey: "mail.action.spam", shortcut: KeyboardShortcut("j", modifiers: [.command, .shift]), enabled: target?.isMessage == true && session?.inbox.offersSpam == true) { target?.perform(.spam) }
            }
            CommandMenu(LocalizedStringKey("shell.menu.message")) {
                item(titleKey: "mail.action.reply", shortcut: KeyboardShortcut("r", modifiers: .command), enabled: allows(.reply)) { target?.perform(.reply) }
                item(titleKey: "mail.action.replyAll", shortcut: KeyboardShortcut("r", modifiers: [.command, .shift]), enabled: allows(.replyAll)) { target?.perform(.replyAll) }
                item(titleKey: "mail.action.forward", shortcut: KeyboardShortcut("f", modifiers: [.command, .shift]), enabled: allows(.forward)) { target?.perform(.forward) }
                item(titleKey: "mail.action.send", shortcut: KeyboardShortcut("d", modifiers: [.command, .shift]), enabled: allows(.send)) { target?.perform(.send) }
                item(titleKey: "mail.action.attachFile", shortcut: KeyboardShortcut("a", modifiers: [.command, .shift]), enabled: allows(.attachFile)) {
                    target?.perform(.attachFile)
                }
                Divider()
                item(titleKey: target?.read == false ? "mail.action.markRead" : "mail.action.markUnread", shortcut: KeyboardShortcut("u", modifiers: [.command, .shift]),
                     enabled: target?.isMessage == true) { target?.perform(target?.read == false ? .markRead : .markUnread) }
                item(titleKey: target?.starred == true ? "mail.action.unstar" : "mail.action.star", shortcut: KeyboardShortcut("l", modifiers: [.command, .shift]),
                     enabled: target?.isMessage == true) { target?.perform(target?.starred == true ? .unstar : .star) }
            }
        }
    }

    private var unreadOnly: Binding<Bool> {
        Binding(get: { session?.inbox.filter == .unread }, set: { session?.inbox.setFilter($0 ? .unread : .all) })
    }

    private func allows(_ action: Action) -> Bool {
        target?.allows(action) == true
    }

    private func item(titleKey: String, shortcut: KeyboardShortcut?, enabled: Bool, action: @escaping () -> Void) -> some View {
        CommandItem(titleKey: titleKey, shortcut: shortcut, enabled: enabled && !locked, action: action)
    }

    private var locked: Bool {
        session?.lock.phase.shut == true
    }

    private func compose() {
        _ = session?.inbox.compose()
    }

    private func search() {
        guard let session else { return }
        Task { await session.inbox.setSearching(true) }
    }

    private func fetch() {
        guard let session else { return }
        Task { await session.sync() }
    }
}

struct MailMenuTarget {
    let front: CardRef?
    let commands: CommandSet
    let read: Bool
    let starred: Bool
    let perform: (Action) -> Void
    var extra: [Action] = []

    var isMessage: Bool {
        if case .message = front { return true }
        return false
    }

    func allows(_ action: Action) -> Bool {
        let slots = commands.main + commands.fan + commands.fold + commands.footLeft + commands.footRight
        return extra.contains(action) || slots.contains { $0.action == action && !$0.off }
    }
}

extension FocusedValues {
    @Entry var mailMenu: MailMenuTarget?
}
