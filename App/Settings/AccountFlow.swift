import Chrome
import Core
import Design
import Google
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

@MainActor
@Observable
final class AccountFlow {
    private(set) var step = AddStep.address
    private(set) var needsAddress = false
    enum Work {
        case connecting, checking, removing

        var key: String {
            switch self {
            case .connecting: "settings.link.connecting"
            case .checking: "settings.link.checking"
            case .removing: "settings.link.removing"
            }
        }
    }

    private(set) var work: Work?
    var busy: Bool { work != nil }
    private(set) var failure: Hint? {
        didSet {
            if let failure { Log.failure(failure.text, detail: failure.detail) }
        }
    }
    private(set) var actedOn: String?
    private(set) var checked: Connector.ID?
    var form: Socket?
    var wanted: [String: Set<Capability>] = [:]
    var values: [String: String] = [:] {
        didSet {
            if oldValue[ProviderPresets.protocolField] != values[ProviderPresets.protocolField] { applyFound() }
        }
    }

    @ObservationIgnored private let setup: any SetupPort
    @ObservationIgnored private let added: @MainActor (Connector.ID) async -> Void
    @ObservationIgnored private var running: Task<SetupFailure?, Never>?
    @ObservationIgnored private var cancelling = false
    @ObservationIgnored private let discovery: any DiscoveryPort
    @ObservationIgnored private var finding: Task<Void, Never>?
    @ObservationIgnored private var found: [[String: String]] = []
    @ObservationIgnored private var filled: [String: String] = [:]

    init(setup: any SetupPort, discovery: any DiscoveryPort = DiscoveryClient(),
         added: @escaping @MainActor (Connector.ID) async -> Void) {
        self.setup = setup
        self.discovery = discovery
        self.added = added
    }

    func discover() {
        finding?.cancel()
        let address = values[ProviderPresets.addressField] ?? ""
        finding = Task {
            let result = await DiscoveryEngine.choices(for: address, using: discovery)
            guard !Task.isCancelled, !result.isEmpty, values[ProviderPresets.addressField] == address else { return }
            found = result
            applyFound()
        }
    }

    var offersKinds: Bool { found.count > 1 }

    func proceed() {
        let address = (values[ProviderPresets.addressField] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let domain = DiscoveryEngine.domain(of: address) else {
            needsAddress = true
            return
        }
        needsAddress = false
        failure = nil
        values[ProviderPresets.addressField] = address
        finding?.cancel()
        found = []
        if ProviderPresets.knowsServers(form?.preset?.values) {
            step = .found(domain)
            return
        }
        step = .searching
        finding = Task {
            let result = await DiscoveryEngine.choices(for: address, using: discovery)
            guard !Task.isCancelled, step == .searching, values[ProviderPresets.addressField] == address else { return }
            found = result
            applyFound()
            step = result.isEmpty ? .manual : .found(domain)
        }
    }

    func back() {
        finding?.cancel()
        failure = nil
        step = .address
    }

    private func forgetFound() {
        finding?.cancel()
        finding = nil
        found = []
        filled = [:]
    }

    private func applyFound() {
        guard let preferred = found.first else { return }
        let preset = form?.preset?.values ?? [:]
        let untouched = { (key: String) in [nil, "", preset[key], self.filled[key]].contains(self.values[key]) }
        let field = ProviderPresets.protocolField
        let choice = untouched(field) ? preferred : (found.first { $0[field] == values[field] } ?? [:])
        var next = values
        for key in ProviderPresets.incomingFields.union(choice.keys) where untouched(key) {
            next[key] = choice[key] ?? preset[key]
        }
        filled = choice
        if next != values { values = next }
    }

    func choose(_ socket: Socket, values preset: [String: String]? = nil) async {
        failure = nil
        switch socket.way {
        case .signIn:
            await add(socket, input: preset.map { .fields($0) } ?? .none)
        case .form, .key:
            forgetFound()
            form = socket
            step = preset == nil ? .address : .renewal
            values = preset ?? socket.preset?.values ?? [:]
        }
    }

    func open(_ sockets: [Socket]) {
        guard let socket = sockets.first else { return }
        failure = nil
        checked = nil
        step = .address
        needsAddress = false
        forgetFound()
        form = socket
        values = socket.preset?.values ?? [:]
    }

    func select(_ socket: Socket) {
        let previous = Set(form?.preset?.values.keys.map { $0 } ?? [])
        var kept = values.filter { !previous.contains($0.key) }
        for (key, value) in socket.preset?.values ?? [:] { kept[key] = value }
        failure = nil
        needsAddress = false
        form = socket
        values = kept
    }

    func claim(_ id: String?) {
        guard id != actedOn else { return }
        if !busy { close() }
        actedOn = id
    }

    func perform(_ step: ConnectorStep, for id: String) {
        claim(id)
        checked = nil
        switch step {
        case .add(let sockets):
            if let socket = sockets.first { Task { await choose(socket) } }
        case .renew(let connector):
            Task { await renew(connector) }
        case .none:
            failure = Hint(text: "settings.setup.unavailable", detail: id == "google" ? GoogleAccess.clientFileName : nil)
        }
    }

    var canCancel: Bool { running != nil }

    func cancel() {
        cancelling = true
        running?.cancel()
    }

    func renew(_ connector: Connector.ID) async {
        guard let renewal = setup.renewal(of: connector) else {
            failure = Hint(text: "settings.setup.unavailable")
            return
        }
        await choose(renewal.socket, values: renewal.values)
    }

    func add(_ socket: Socket, input: Input) async {
        guard !busy else { return }
        work = .connecting
        failure = nil
        checked = nil
        cancelling = false
        let owner = actedOn
        let task = Task { @MainActor () -> SetupFailure? in
            do throws(SetupFailure) {
                let connector = try await self.setup.add(socket, input: input)
                await self.added(connector.id)
                return nil
            } catch {
                return error
            }
        }
        running = task
        let outcome = await task.value
        running = nil
        if let outcome {
            failure = cancelling || outcome == .cancelled ? nil : outcome.hint
        } else {
            if let owner { wanted[owner] = nil }
            close()
        }
        self.work = nil
    }

    func probe(_ connector: Connector.ID) async {
        guard !busy else { return }
        work = .checking
        failure = nil
        checked = nil
        do throws(SetupFailure) {
            _ = try await setup.probe(connector)
            checked = connector
        } catch {
            failure = error.hint
        }
        work = nil
    }

    func remove(_ connectors: [Connector.ID]) async {
        guard !busy else { return }
        work = .removing
        failure = nil
        checked = nil
        for connector in connectors {
            do {
                try await setup.remove(connector)
            } catch {
                failure = Hint.failed(error)
            }
        }
        work = nil
    }

    func signOut(retiring: Bool = false) async -> Bool {
        guard !busy else { return false }
        claim(nil)
        work = .removing
        failure = nil
        let failed = retiring ? await SignOutEngine.retire(setup: setup) : await SignOutEngine.run(setup: setup)
        work = nil
        guard failed.isEmpty else {
            let names = failed.map { failure in
                let name = setup.connectors.first { $0.id == failure.connector }.map {
                    $0.account.isEmpty ? String(localized: String.LocalizationValue($0.title)) : $0.account
                } ?? failure.connector
                return name + " (" + failure.reason + ")"
            }
            failure = Hint(text: SettingsState.notDoneKey, detail: names.joined(separator: ", "))
            return false
        }
        return true
    }

    func close() {
        forgetFound()
        form = nil
        values = [:]
        failure = nil
        step = .address
        needsAddress = false
    }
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
            .frame(height: CGFloat(Tokens.Spacing.step28))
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
