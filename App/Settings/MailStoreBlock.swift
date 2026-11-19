import AppKit
import Chrome
import Core
import Design
import Hub
import Mail
import SwiftUI

struct MailStoreBlock: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    @State private var folderName: String?

    private var state: SettingsState { context.state }

    var body: some View {
        if context.mailboxes(context.readings).contains(where: { !context.inbox.ranges($0.id).isEmpty }) {
            BlockHead(key: "settings.mailStore.head")
            attachments
            limit
            folder
                .task(id: state.mailStore.folder) {
                    folderName = state.mailStore.folder.flatMap(FolderBookmarkStore.open).map {
                        ($0.url.appendingPathComponent(AppIdentity.mailAttachmentFolder).path as NSString).abbreviatingWithTildeInPath
                    }
                }
        }
    }

    private var attachments: some View {
        FieldRow(label: appearance.text("settings.mailStore.attachments")) {
            ToggleSwitch(isOn: Binding(get: { state.mailStore.attachments }, set: { value in
                state.setStoreAttachments(value)
                settle()
            }), labelKey: "settings.mailStore.attachments")
        }
    }

    private var limit: some View {
        let current = state.mailStore.limit
        return FieldRow(label: appearance.text("settings.mailStore.limit")) {
            ChoiceButton(label: appearance.text(current.key)) {
                MailStoreLimit.allCases.map { option in
                    .row(MenuItem(id: option.rawValue, label: appearance.text(option.key),
                                  check: option == current ? appearance.text(SettingsKeys.menuCheck) : nil) {
                        state.setStoreLimit(option)
                        settle()
                    })
                }
            }
        }
    }

    private var folder: some View {
        let custom = state.mailStore.folder != nil
        return FieldRow(label: appearance.text("settings.mailStore.folder"),
                           sub: custom ? folderName.map { Text(verbatim: $0) } : nil, line: false) {
            ChoiceButton(label: appearance.text(custom ? "settings.mailStore.folder.custom" : "settings.value.default")) {
                [
                    .row(MenuItem(id: "folder.default", label: appearance.text("settings.value.default"),
                                  check: custom ? nil : appearance.text(SettingsKeys.menuCheck)) { relocate(to: nil) }),
                    .row(MenuItem(id: "folder.custom", label: appearance.text("settings.mailStore.folder.custom"),
                                  check: custom ? appearance.text(SettingsKeys.menuCheck) : nil) { choose() }),
                ]
            }
        }
    }

    private func settle() {
        Task { await context.inbox.settleAttachments() }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let bookmark = try? FolderBookmarkStore.bookmark(for: url) else {
            state.notify("settings.toast.mailStoreMove", failed: true)
            return
        }
        relocate(to: bookmark)
    }

    private func relocate(to bookmark: Data?) {
        guard bookmark != state.mailStore.folder else { return }
        Task {
            let moved = await context.inbox.moveAttachments(to: bookmark) { state.setStoreFolder(bookmark) }
            if moved {
                await context.inbox.settleAttachments()
            } else {
                state.notify("settings.toast.mailStoreMove", failed: true)
            }
        }
    }
}

struct MailboxImagesRow: View {
    @Environment(\.appearance) private var appearance
    let state: SettingsState
    let connector: Connector

    var body: some View {
        FieldRow(label: appearance.text("settings.privacy.images")) {
            ToggleSwitch(isOn: Binding(get: { state.loadImages(connector.id) }, set: { state.setLoadImages($0, for: connector.id) }),
                         labelKey: "settings.privacy.images")
        }
    }
}

struct MailboxNameRow: View {
    @Environment(\.appearance) private var appearance
    let state: SettingsState
    let connector: Connector

    var body: some View {
        FieldRow(label: appearance.text("settings.account.name")) {
            ValueField(
                text: Binding(get: { state.mailboxName(connector.id) }, set: { state.setMailboxName($0, for: connector.id) }),
                labelKey: "settings.account.name", prompt: appearance.text("settings.account.name.prompt"))
        }
    }
}

struct MailboxRangeRow: View {
    @Environment(\.appearance) private var appearance
    let state: SettingsState
    let inbox: InboxState
    let connector: Connector

    var body: some View {
        let offered = inbox.ranges(connector.id)
        if offered.count > 1 {
            let current = state.range(connector.id).resolved(in: offered)
            FieldRow(label: appearance.text("settings.mailStore.period")) {
                ChoiceButton(label: appearance.text(current.key)) {
                    offered.map { option in
                        .row(MenuItem(id: option.rawValue, label: appearance.text(option.key),
                                      check: option == current ? appearance.text(SettingsKeys.menuCheck) : nil) {
                            choose(option)
                        })
                    }
                }
            }
        }
    }

    private func choose(_ option: MailboxRange) {
        state.setRange(option, for: connector.id)
        Task { await inbox.rangeChanged(connector.id) }
    }
}

struct MailboxServerCopyRow: View {
    @Environment(\.appearance) private var appearance
    let state: SettingsState
    let inbox: InboxState
    let connector: Connector

    var body: some View {
        if inbox.inboxOnly(connector.id) {
            let current = state.serverCopy(connector.id)
            FieldRow(label: appearance.text("settings.account.serverCopy")) {
                ChoiceButton(label: appearance.text(current.key)) {
                    ServerCopy.allCases.map { option in
                        .row(MenuItem(id: option.rawValue, label: appearance.text(option.key),
                                      check: option == current ? appearance.text(SettingsKeys.menuCheck) : nil) {
                            state.setServerCopy(option, for: connector.id)
                        })
                    }
                }
            }
        }
    }
}

struct SignatureBlock: View {
    @Environment(\.appearance) private var appearance
    let state: SettingsState
    let connector: Connector

    private var who: String { connector.account.isEmpty ? appearance.string(connector.title) : connector.account }

    var body: some View {
        BlockHead(text: Text(verbatim: appearance.format("settings.signature.head", who)), truncation: .middle)
        if let signature = state.signature(connector.id) {
            editor(signature)
            FieldRow(label: appearance.text("settings.signature.new"), sub: appearance.text("settings.signature.new.sub")) {
                ToggleSwitch(isOn: Binding(get: { signature.onCompose }, set: { state.setSignatureOnCompose($0, for: connector.id) }),
                             labelKey: "settings.signature.new")
            }
            FieldRow(label: appearance.text("settings.signature.above"), line: false) {
                ToggleSwitch(isOn: Binding(get: { signature.aboveQuote }, set: { state.setSignatureAboveQuote($0, for: connector.id) }),
                             labelKey: "settings.signature.above")
            }
        } else {
            BlockNote(text: appearance.text("settings.signature.empty"))
        }
    }

    private func editor(_ signature: MailboxSignature) -> some View {
        TextEditor(text: Binding(get: { signature.text }, set: { state.setSignature($0, for: connector.id) }))
            .scrollContentBackground(.hidden)
            .font(.face(Tokens.TextSize.body))
            .foregroundStyle(appearance.color(\.ink))
            .accessibilityLabel(Text(verbatim: appearance.format("settings.signature.area", who)))
            .padding(.vertical, CGFloat(Tokens.Spacing.step8))
            .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
            .frame(minHeight: CGFloat(Tokens.Size.signatureEditorMinHeight))
            .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.notice)).fill(appearance.color(\.well)))
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.top, CGFloat(Tokens.Spacing.step4))
            .padding(.bottom, CGFloat(Tokens.Spacing.step8))
    }
}
