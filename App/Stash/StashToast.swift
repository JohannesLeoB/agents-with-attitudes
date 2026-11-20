import AppKit
import Chrome
import Design
import Shell
import Stash
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct StashToast: View {
    @Environment(\.appearance) private var appearance
    @Environment(StashState.self) private var app

    var body: some View {
        if let phrase = app.toast {
            let serial = app.toastSerial
            ToastView(message: Text(verbatim: appearance.say(phrase)), undoLabel: app.toastUndo == nil ? nil : appearance.text("shell.action.undo"),
                      onUndo: app.toastUndo == nil ? nil : { _ = app.undoLast() }, failed: app.toastFailed, onDismiss: { app.dismissToast(serial) })
                .id(serial)
        }
    }
}
