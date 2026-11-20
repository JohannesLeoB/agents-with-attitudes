import AppKit
import Chrome
import Core
import Design
import Hub
import Observation
import Shell
import SwiftUI
import UniformTypeIdentifiers

@MainActor @Observable
final class AccountActions {
    private(set) var refused: Hint?
    let exporter: ExportState

    init(exporter: ExportState) {
        self.exporter = exporter
    }

    func signOut(retiring: Bool, context: SettingsContext) {
        Task {
            refused = nil
            guard await context.flow.signOut(retiring: retiring) else {
                refused = context.flow.failure
                return
            }
            context.state.notify(retiring ? "settings.retire.done" : "settings.signOut.done")
            try? await Task.sleep(for: .seconds(Tokens.Duration.toast))
            if let error = await AppRelaunch.run() {
                refused = Hint(text: SettingsState.notDoneKey, detail: error.localizedDescription)
            }
        }
    }

    func export(state: SettingsState) {
        let panel = NSSavePanel()
        panel.appearance = ForeignContent.panel
        panel.allowedContentTypes = [.zip]
        panel.nameFieldStringValue = exporter.fileName
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Task {
            if await exporter.run(to: url) {
                state.notify("settings.toast.exportSaved")
            } else {
                state.notify("settings.toast.exportFailed", failed: true) { self.export(state: state) }
            }
        }
    }
}
