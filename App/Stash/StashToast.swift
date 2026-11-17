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
    @Environment(AppState.self) private var app

    var body: some View {
        if let text = app.toast {
            let serial = app.toastSerial
            ToastView(message: Text(verbatim: text), undoLabel: app.toastUndo == nil ? nil : appearance.text("stash.toast.undo"),
                      onUndo: app.toastUndo == nil ? nil : { _ = app.undoLast() }, onDismiss: { app.dismissToast(serial) })
                .id(serial)
        }
    }
}
