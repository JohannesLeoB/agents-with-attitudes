import Assistant
import Chrome
import Core
import Design
import Hub
import Mail
import Shell
import SwiftUI

struct MailToast: View {
    @Environment(\.appearance) private var appearance
    let inbox: InboxState

    var body: some View {
        if let toast = inbox.toast {
            ToastView(message: text(toast),
                      undoLabel: label(toast),
                      onUndo: act(toast), failed: toast.kind.failed,
                      lasts: toast.lasts.map { Double($0.components.seconds) },
                      onDismiss: { inbox.dismissToast(toast.serial) })
                .id(toast.serial)
        }
    }

    private func label(_ toast: Toast) -> Text? {
        if toast.retries { return appearance.text(toast.kind.retryKey) }
        return toast.undoable ? appearance.text("shell.action.undo") : nil
    }

    private func act(_ toast: Toast) -> (() -> Void)? {
        if toast.retries { return { Task { await inbox.retryToast() } } }
        return toast.undoable ? { Task { await inbox.undoToast() } } : nil
    }

    private func text(_ toast: Toast) -> Text {
        if let date = toast.kind.date {
            return Text(verbatim: appearance.format(toast.kind.key, MessageDate.plan(date, now: inbox.now, appearance: appearance)))
        }
        if let count = toast.kind.count { return Text(verbatim: appearance.format(toast.kind.key, String(count))) }
        if let name = toast.kind.name { return Text(verbatim: appearance.format(toast.kind.key, name)) }
        return appearance.text(toast.kind.key)
    }
}
