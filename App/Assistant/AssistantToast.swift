import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct AssistantToast: View {
    @Environment(\.appearance) private var appearance
    let chat: ChatState

    var body: some View {
        if let note = chat.note {
            switch note {
            case .deleted(let title):
                ToastView(message: Text(verbatim: appearance.format("shell.assistantThread.deleted", title)), undoLabel: appearance.text("shell.action.undo"),
                          onUndo: chat.undo, onDismiss: chat.dismiss)
                    .id(chat.noteSerial)
            case .rejected(let failure):
                ToastView(message: Text(verbatim: message(failure)), failed: true, onDismiss: chat.dismiss)
                    .id(chat.noteSerial)
            case .privacyUnreadable:
                ToastView(message: appearance.text("assistant.failure.generic"), failed: true, onDismiss: chat.dismiss)
                    .id(chat.noteSerial)
            case .unsaved:
                ToastView(message: appearance.text("shell.assistantThread.unsaved"), failed: true, onDismiss: chat.dismiss)
                    .id(chat.noteSerial)
            }
        }
    }

    private func message(_ failure: AttachmentFailure) -> String {
        switch failure {
        case .unsupported(let name): appearance.format("shell.assistantAttachment.unsupported", name)
        case .tooLarge(let name): appearance.format("shell.assistantAttachment.tooLarge", name)
        case .unreadable(let name): appearance.format("shell.assistantAttachment.unreadable", name)
        }
    }
}
