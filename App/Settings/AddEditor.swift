import Chrome
import Core
import Design
import Hub
import Mail
import Observation
import SwiftUI

enum AddStep: Equatable {
    case address
    case searching
    case found(String)
    case manual
    case renewal
}

struct AddEditor: View {
    @Environment(\.appearance) private var appearance
    @Bindable var flow: AccountFlow
    let sockets: [Socket]
    let socket: Socket
    var added: (() -> Void)?
    var cancelled: (() -> Void)?
    @FocusState private var focused: Field.ID?

    private var fields: [Field] {
        switch socket.way {
        case .form(let fields), .key(let fields): fields
        case .signIn: []
        }
    }

    private var buttonKey: String {
        switch socket.way {
        case .key: "settings.action.connect"
        case .form: "settings.action.addAccount"
        case .signIn: "settings.account.signIn"
        }
    }

    @State private var missing: [Field] = []

    private var ready: Bool { lacking.isEmpty }

    private var lacking: [Field] {
        switch socket.way {
        case .signIn: []
        case .form: fields.filter { ProviderPresets.requiredFields.contains($0.id) && !filled($0) }
        case .key: fields.filter { !$0.optional && !filled($0) }
        }
    }

    private var stepped: Bool {
        guard case .form = socket.way else { return false }
        return ProviderPresets.steps(Set(fields.map(\.id)))
    }

    var body: some View {
        VStack(spacing: 0) {
            if stepped { steps } else { plain }
        }
        .onAppear {
            focused = stepped ? ProviderPresets.addressField : fields.first { choices(of: $0) == nil }?.id
        }
        .onChange(of: flow.values) { missing = [] }
        .onChange(of: focused) { left, _ in
            if !stepped, left == ProviderPresets.addressField { flow.discover() }
        }
    }

    @ViewBuilder
    private var plain: some View {
        providerPicker
        ForEach(fields) { field in row(field) }
        notices
        actions(primary: buttonKey, back: false)
    }

    @ViewBuilder
    private var steps: some View {
        switch flow.step {
        case .address:
            ForEach(fields.filter { $0.id == ProviderPresets.addressField }) { field in row(field) }
            providerPicker
            if flow.needsAddress {
                BlockNotice(kind: .failure, title: appearance.text("settings.add.check"), text: appearance.text("settings.account.needAddress"))
            }
            FieldRow(label: Text(verbatim: ""), line: false) {
                HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                    TextButton(label: appearance.text("settings.account.continue"), kind: .accent) { flow.proceed() }
                    cancelButton
                }
            }
        case .searching:
            BlockNotice(kind: .warning, title: appearance.text("settings.account.searching"), text: Text(verbatim: value(ProviderPresets.addressField)))
            FieldRow(label: Text(verbatim: ""), line: false) { cancelButton }
        case .found(let domain):
            BlockNotice(kind: .success, title: appearance.text("settings.account.found"),
                        text: Text(verbatim: appearance.format("settings.account.foundText", domain)))
            ForEach(fields.filter(shownWhenFound)) { field in row(field) }
            notices
            actions(primary: "settings.account.signIn", back: true)
        case .manual:
            BlockNotice(kind: .warning, title: appearance.text("settings.account.notFound"), text: appearance.text("settings.account.notFoundText"))
            ForEach(fields) { field in row(field) }
            notices
            actions(primary: "settings.account.signIn", back: true)
        case .renewal:
            ForEach(fields) { field in row(field) }
            notices
            actions(primary: buttonKey, back: false)
        }
    }

    @ViewBuilder
    private var providerPicker: some View {
        if sockets.count > 1 {
            FieldRow(label: appearance.text("settings.account.provider")) {
                ChoiceButton(label: appearance.text(socket.title)) {
                    sockets.map { choice in
                        .row(MenuItem(id: choice.id, label: appearance.text(choice.title),
                                      checked: choice.id == socket.id) {
                            flow.select(choice)
                        })
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var notices: some View {
        if !missing.isEmpty {
            BlockNotice(kind: .failure, title: appearance.text("settings.add.check"),
                        text: Text(verbatim: appearance.format("settings.add.missing",
                                                               missing.map { appearance.string(title($0)) }.joined(separator: ", "))))
        }
        if let failure = flow.failure {
            BlockNotice(kind: .failure, title: appearance.text("settings.add.failed.title"),
                        text: Text(verbatim: [failure.line(appearance), failure.detail].compactMap { $0 }.joined(separator: "\n")))
                .textSelection(.enabled)
        }
    }

    private func actions(primary: String, back: Bool) -> some View {
        FieldRow(label: Text(verbatim: ""), sub: flow.work.map { appearance.text($0.key) }, line: false) {
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                TextButton(label: appearance.text(primary), kind: .accent, disabled: flow.busy) { submit() }
                if back {
                    TextButton(label: appearance.text("settings.account.back"), kind: .neutral, disabled: flow.busy) { flow.back() }
                }
                cancelButton
            }
        }
    }

    private var cancelButton: some View {
        TextButton(label: appearance.text("common.cancel"), kind: .plain) {
            if flow.busy {
                flow.cancel()
            } else {
                flow.close()
                cancelled?()
            }
        }
    }

    private func row(_ field: Field) -> some View {
        FieldRow(label: appearance.text(title(field))) { entry(field) }
    }

    private func title(_ field: Field) -> String {
        stepped ? ProviderPresets.stepTitle(field.id) ?? field.title : field.title
    }

    private func shownWhenFound(_ field: Field) -> Bool {
        ProviderPresets.foundFields.contains(field.id) && (field.id != ProviderPresets.protocolField || flow.offersKinds)
    }

    @ViewBuilder
    private func entry(_ field: Field) -> some View {
        if let options = choices(of: field) {
            let current = options.contains(value(field.id)) ? value(field.id)
                : ProviderPresets.derivedChoice(field: field.id, in: flow.values) ?? options.first ?? value(field.id)
            ChoiceButton(label: appearance.text(ProviderPresets.choiceKey(field: field.id, option: current))) {
                options.map { option in
                    .row(MenuItem(id: option, label: appearance.text(ProviderPresets.choiceKey(field: field.id, option: option)),
                                  checked: option == current) {
                        flow.values[field.id] = option
                    })
                }
            }
        } else {
            EntryField(text: Binding(get: { flow.values[field.id] ?? "" }, set: { flow.values[field.id] = $0 }),
                       prompt: appearance.text(promptKey(field)), labelKey: field.title, secret: field.secret, alignment: .trailing,
                       contentType: contentType(field), focus: $focused, equals: field.id) {
                if stepped, flow.step == .address {
                    flow.proceed()
                } else if !stepped, field.id == ProviderPresets.addressField, !ready {
                    flow.discover()
                } else {
                    submit()
                }
            }
            .frame(height: CGFloat(Tokens.Size.controlHeight))
        }
    }

    private func promptKey(_ field: Field) -> String {
        if field.secret { return "settings.field.prompt.secret" }
        if field.id == ProviderPresets.addressField { return "settings.field.prompt.address" }
        return field.optional ? "settings.field.prompt.optional" : "settings.field.prompt.text"
    }

    private func contentType(_ field: Field) -> NSTextContentType? {
        if field.secret { return .password }
        return field.id == ProviderPresets.addressField ? .username : nil
    }

    private func choices(of field: Field) -> [String]? {
        ProviderPresets.choices(for: field.id)
    }

    private func value(_ id: Field.ID) -> String {
        flow.values[id] ?? ""
    }

    private func filled(_ field: Field) -> Bool {
        !value(field.id).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func submit() {
        missing = lacking
        guard ready, !flow.busy else { return }
        let input: Input = if case .signIn = socket.way { .none } else { .fields(flow.values) }
        Task {
            await flow.add(socket, input: input)
            if flow.form == nil { added?() }
        }
    }
}
