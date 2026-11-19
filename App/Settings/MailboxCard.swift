import Chrome
import Core
import Design
import Hub
import Mail
import SwiftUI

struct MailboxCard: View {
    let context: SettingsContext
    let connector: Connector

    var body: some View {
        VStack(spacing: 0) {
            MailboxNameRow(state: context.state, connector: connector)
            MailboxImagesRow(state: context.state, connector: connector)
            MailboxRangeRow(state: context.state, inbox: context.inbox, connector: connector)
            MailboxServerCopyRow(state: context.state, inbox: context.inbox, connector: connector)
            SignatureBlock(state: context.state, connector: connector)
        }
    }

    @MainActor
    static func name(_ connector: Connector, state: SettingsState, appearance: Appearance) -> String {
        let own = state.mailboxName(connector.id)
        guard own.isEmpty else { return own }
        return connector.account.isEmpty ? appearance.string(connector.title) : connector.account
    }
}

struct AllMailboxesCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext

    private var state: SettingsState { context.state }

    var body: some View {
        VStack(spacing: 0) {
            BlockHead(key: "settings.mail.read")
            FieldRow(label: appearance.text("settings.privacy.images"),
                     sub: appearance.text(state.privacy.loadImages ? "settings.privacy.images.on" : "settings.privacy.images.off"), line: false) {
                ToggleSwitch(isOn: Binding(get: { state.privacy.loadImages }, set: { value in state.updatePrivacy { $0.loadImages = value } }),
                             labelKey: "settings.privacy.images")
            }
            BlockHead(key: "settings.mail.compose")
            undoSend
            MailStoreBlock(context: context)
        }
    }

    private var undoSend: some View {
        let current = state.undoSend
        return FieldRow(label: appearance.text("settings.mail.undoSend"), line: false) {
            ChoiceButton(label: Text(verbatim: label(current))) {
                UndoSend.allCases.map { option in
                    .row(MenuItem(id: option.rawValue, label: Text(verbatim: label(option)),
                                  check: option == current ? appearance.text(SettingsKeys.menuCheck) : nil) {
                        state.setUndoSend(option)
                    })
                }
            }
        }
    }

    private func label(_ option: UndoSend) -> String {
        guard option != .off else { return appearance.string("settings.mail.undoOff") }
        return appearance.format("settings.mail.undoSeconds", String(option.seconds))
    }
}
