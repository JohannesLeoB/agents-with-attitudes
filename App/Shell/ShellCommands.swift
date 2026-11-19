import AppKit
import SwiftUI
import WebKit

struct ShellCommands: Commands {
    let session: AppSession?

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            item(titleKey: "shell.menu.releaseNotes", shortcut: nil, enabled: session != nil) { session?.releaseNotes.show() }
        }
        CommandGroup(replacing: .appSettings) {
            item(titleKey: "shell.menu.settings", shortcut: KeyboardShortcut(",", modifiers: .command), enabled: session != nil) { session?.desk.select("settings") }
        }
        CommandGroup(replacing: .undoRedo) {
            item(titleKey: "shell.action.undo", shortcut: KeyboardShortcut("z", modifiers: .command), enabled: session != nil) { undo() }
            item(titleKey: "shell.menu.redo", shortcut: KeyboardShortcut("z", modifiers: [.command, .shift]), enabled: session?.redo.possible == true) { redo() }
        }
        CommandGroup(replacing: .printItem) {
            item(titleKey: "shell.menu.snapshot", shortcut: KeyboardShortcut("p", modifiers: [.command, .option, .shift]), enabled: session != nil) { WindowSnapshot.save() }
        }
        CommandMenu(LocalizedStringKey("shell.menu.goTo")) {
            item(titleKey: "shell.menu.find", shortcut: KeyboardShortcut("k", modifiers: .command), enabled: session != nil) { session?.toggleSearch() }
            Divider()
            if let session {
                ForEach(Array(session.desk.directory.areas.enumerated()), id: \.element.id) { index, entry in
                    Button { session.desk.select(entry.id) } label: {
                        entry.title.map { Text(verbatim: $0) } ?? Text(LocalizedStringKey(entry.titleKey))
                    }
                    .keyboardShortcut(Self.digits.indices.contains(index) ? KeyboardShortcut(KeyEquivalent(Self.digits[index]), modifiers: .command) : nil)
                    .disabled(session.lock.phase.shut)
                }
            }
        }
    }

    private static let digits = Array("123456789")

    private func item(titleKey: String, shortcut: KeyboardShortcut?, enabled: Bool, action: @escaping () -> Void) -> some View {
        CommandItem(titleKey: titleKey, shortcut: shortcut, enabled: enabled && session?.lock.phase.shut != true, action: action)
    }

    private var editing: Bool {
        guard let responder = NSApp.keyWindow?.firstResponder else { return false }
        if responder is NSText { return true }
        var view = responder as? NSView
        while let current = view {
            if current is WKWebView { return true }
            view = current.superview
        }
        return false
    }

    private func undo() {
        if !editing, let session, session.panes[session.desk.currentID]?.undo() == true { return }
        NSApp.sendAction(Selector(("undo:")), to: nil, from: nil)
    }

    private func redo() {
        NSApp.sendAction(Selector(("redo:")), to: nil, from: nil)
    }
}

struct CommandItem: View {
    let titleKey: String
    let shortcut: KeyboardShortcut?
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) { Text(LocalizedStringKey(titleKey)) }
            .keyboardShortcut(shortcut)
            .disabled(!enabled)
    }
}

@MainActor
@Observable
final class RedoWatch {
    private(set) var possible = false
    @ObservationIgnored private let center: NotificationCenter
    @ObservationIgnored private var observer: (any NSObjectProtocol)?

    init(center: NotificationCenter = .default) {
        self.center = center
        observer = center.addObserver(forName: NSApplication.didUpdateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.look() }
        }
    }

    isolated deinit {
        if let observer { center.removeObserver(observer) }
    }

    private func look() {
        let next = NSApp.keyWindow?.firstResponder?.undoManager?.canRedo == true
        if next != possible { possible = next }
    }
}

extension FocusedValues {
    @Entry var openArea: String?
}
