import AppKit
import Chrome
import Core
import Design
import Hub
import Mail
import PDFKit
import SwiftUI
import UniformTypeIdentifiers

extension AppSession {
    func perform(_ action: Action, message id: String, undoable: Bool = true, fromMenu: Bool = false) {
        if inbox.perform(action, message: id, undoable: undoable, fromMenu: fromMenu) { return }
        switch action {
        case .print: Task { await MessageExport.printMail(inbox, id, settings: settings) }
        case .pdf: Task { await MessageExport.savePDF(inbox, id, settings: settings) }
        default: break
        }
    }

    func perform(_ action: Action, name: String, address: String) {
        if inbox.perform(action, name: name, address: address) { return }
        switch action {
        case .copyAddress:
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(address, forType: .string)
            inbox.announce(.addressCopied)
        case .editContact:
            guard let contact = inbox.contact(address) else { return }
            inbox.contacts.editing = contact.id
            openSettingsCard(.section(.contacts))
        default: break
        }
    }

    func personEntries(name: String, address: String, appearance: Appearance) -> [MenuEntry] {
        MenuLine.entries(MenuEngine.person(address: address, contact: inbox.contact(address) != nil), appearance: appearance) { action in
            self.perform(action, name: name, address: address)
        }
    }

    func switchMailbox(_ id: Connector.ID, appearance: Appearance) {
        guard id != inbox.selectedConnector, !mailboxSwitching else { return }
        let inbox = self.inbox
        guard !appearance.still else {
            Task { await inbox.selectAccount(id) }
            return
        }
        mailboxSwitching = true
        Task {
            try? await Task.sleep(for: .seconds(Tokens.Duration.switchIn + Tokens.Duration.glassDelay))
            mailboxSwitching = false
            await inbox.selectAccount(id)
        }
    }

    func openMailCard(of account: Connector?) {
        guard let account, let info = assembly.catalog.info(forProvider: account.provider) else {
            return openSettingsCard(.section(.newMailAccount))
        }
        openSettingsCard(info.listsAccounts ? .mailAccount(account.id) : .service(info.id))
    }

    func openSettings(for target: SettingsTarget) {
        switch target {
        case .connector(let id): openMailCard(of: assembly.connections.setup.connectors.first { $0.id == id })
        }
    }

    func openMailboxCard(of account: Connector?) {
        guard let account else { return openMailCard(of: nil) }
        openSettingsCard(.mailbox(account.id))
    }

    var hasProjectRoot: Bool {
        assembly.roots.current() != nil
    }

    func openSettingsCard(_ entry: SettingsEntry) {
        settings.show(entry)
        desk.select("settings")
    }
}

extension AppSession {
    func help(_ action: Action, appearance: Appearance) -> String {
        if action == .overview { return appearance.count("mail.overview.tip", inbox.stackCount) }
        if action == .foldColumn { return appearance.format("chrome.lane.fold.named", appearance.string("area.mail.lane.trailing")) }
        return appearance.string(action.key)
    }

    func attachFiles(to id: UUID) {
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK else { return }
        attach(urls: panel.urls, to: id)
    }

    func attach(urls: [URL], to id: UUID) {
        let inbox = self.inbox
        Task {
            for url in urls {
                guard let data = await BackgroundFileRead.data(at: url) else {
                    inbox.announce(.attachmentFailed)
                    continue
                }
                let mime = UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
                inbox.attach(id, filename: url.lastPathComponent, mimeType: mime, data: data)
            }
        }
    }
}

extension Action {
    var shortcut: KeyboardShortcut? {
        switch self {
        case .reply: KeyboardShortcut("r", modifiers: .command)
        case .replyAll: KeyboardShortcut("r", modifiers: [.command, .shift])
        case .forward: KeyboardShortcut("f", modifiers: [.command, .shift])
        case .saveDraft: KeyboardShortcut("s", modifiers: .command)
        case .print: KeyboardShortcut("p", modifiers: .command)
        case .send: KeyboardShortcut("d", modifiers: [.command, .shift])
        case .attachFile: KeyboardShortcut("a", modifiers: [.command, .shift])
        case .archive: KeyboardShortcut("a", modifiers: [.command, .control])
        case .spam: KeyboardShortcut("j", modifiers: [.command, .shift])
        case .markRead, .markUnread: KeyboardShortcut("u", modifiers: [.command, .shift])
        case .star, .unstar: KeyboardShortcut("l", modifiers: [.command, .shift])
        default: nil
        }
    }
}

extension MenuLine {
    @MainActor
    static func entries(_ lines: [MenuLine], appearance: Appearance, warns: Bool = true, run: @escaping (Action) -> Void) -> [MenuEntry] {
        lines.enumerated().map { index, line in
            let id = String(index)
            switch line {
            case .separator: return .separator(id: id)
            case .head(let text): return .head(id: id, label: Text(verbatim: text))
            case .item(let action, let checked):
                return .row(MenuItem(id: id, label: appearance.text(action.key), checked: checked,
                                     danger: warns && action.danger) { run(action) })
            }
        }
    }
}
