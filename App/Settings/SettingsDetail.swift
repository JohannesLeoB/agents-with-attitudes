import AppKit
import Assistant
import Chrome
import Core
import Design
import Google
import Hub
import Mail
import Observation
import Project
import Stash
import Storage
import SwiftUI
import UniformTypeIdentifiers

struct SettingsDetail: View {
    let context: SettingsContext
    let id: String
    var disconnecting = false

    var body: some View {
        switch SettingsEntry(id: id) {
        case .service(let service):
            if let info = context.catalog.info(service) {
                IntegrationCard(context: context, info: info, disconnecting: disconnecting)
            }
        case .section(let section): card(section)
        case .area(let area): AreaCard(context: context, id: area)
        case .dataset(let area, let dataset):
            if let shelf = context.areas.shelves[area], let item = shelf.datasets.first(where: { $0.id == dataset }) {
                VStack(spacing: 0) {
                    DatasetBlock(shelf: shelf, dataset: item, packs: context.packs)
                }
                .onAppear { shelf.refreshPacks() }
            }
        case .pack(let pack): PackCard(context: context, id: pack)
        case .mailbox(let inlet):
            if let inlet = context.mailbox(inlet, context.readings) { MailboxCard(context: context, inlet: inlet) }
        case nil: EmptyView()
        }
    }

    @ViewBuilder
    private func card(_ section: SettingsSection) -> some View {
        switch section {
        case .profile: ProfileCard(state: context.state)
        case .appearance: AppearanceCard(state: context.state)
        case .lock: LockCard(state: context.state)
        case .account: AccountCard(context: context)
        case .companyData:
            CompanyCard(state: context.state)
                .onAppear { for shelf in context.areas.shelves.values { shelf.refreshPacks() } }
        case .companyProjects: ProjectFormCard(form: context.form)
        case .contacts: ContactCard(context: context)
        case .keyInventory: KeyCard(context: context)
        case .allMailboxes: AllMailboxesCard(context: context)
        case .templates: TemplatesCard(state: context.state)
        case .projectFolder: FolderConnectorCard(folders: context.folders, state: context.state)
        case .folders: FoldersCard(context: context)
        case .assistant: AssistantSettingsCard(state: context.state, privacy: context.privacy, conversation: context.conversation)
        case .about: AboutCard()
        }
    }
}

struct TemplatesCard: View {
    @Environment(\.appearance) private var appearance
    let state: SettingsState

    var body: some View {
        VStack(spacing: 0) {
            if state.templates.isEmpty { BlockNote(text: appearance.text("settings.templates.none")) }
            ForEach(state.templates) { template in
                FieldRow(label: Text(verbatim: template.name), sub: template == state.currentTemplate ? appearance.text("settings.templates.used") : nil,
                         line: template != state.templates.last) {
                    ConfirmPill(
                        label: appearance.text("settings.contacts.remove"),
                        question: appearance.text("settings.templates.remove.question"),
                        yes: appearance.text("settings.contacts.remove"),
                        no: appearance.text("confirm.no"),
                        holdHint: Text(verbatim: appearance.format("settings.confirm.hold", appearance.string("settings.contacts.remove"))),
                        showsProgress: false,
                        onYes: { if !state.removeTemplate(template) { state.notify(SettingsKeys.failedUnknown, failed: true) } }
                    )
                    .rowPill()
                }
            }
        }
    }

    static func add(state: SettingsState) {
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.allowedContentTypes = TemplateStore.extensions.compactMap { UTType(filenameExtension: $0) }
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if !state.addTemplate(from: url) { state.notify(SettingsKeys.failedUnknown, failed: true) }
    }
}

struct CompanyCard: View {
    @Environment(\.appearance) private var appearance
    let state: SettingsState

    var body: some View {
        VStack(spacing: 0) {
            ForEach(CompanyEntry.allCases, id: \.self) { entry in
                FieldRow(label: appearance.text(entry.key), line: entry != CompanyEntry.allCases.last) {
                    ValueField(
                        text: Binding(get: { state.company[entry.rawValue] ?? "" }, set: { state.setCompany(entry, $0) }),
                        labelKey: entry.key, prompt: appearance.text(entry.promptKey))
                }
            }
            BlockHead(key: "settings.imprint.head")
            ForEach(ImprintEntry.allCases, id: \.self) { entry in
                FieldRow(label: appearance.text(entry.key), line: entry != ImprintEntry.allCases.last) {
                    ValueField(
                        text: Binding(get: { state.imprint[entry.rawValue] ?? "" }, set: { state.setImprint(entry, $0) }),
                        labelKey: entry.key, prompt: appearance.text(entry.promptKey))
                }
            }
        }
    }
}

struct FoldersCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext

    var body: some View {
        let source = context.readings.first { $0.info.id == "airtable" && $0.state == .connected }
        VStack(spacing: 0) {
            FieldRow(label: appearance.text("projects.folder.root"), sub: context.folders.root.map { Text(verbatim: $0.path) }) {
                ProjectRootValue(folders: context.folders)
            }
            row("settings.folders.projects", context.roots.current().map { Text(verbatim: driveRootName($0, appearance)) })
            row("settings.folders.data", source.map { appearance.text($0.info.nameKey) })
            FieldRow(label: appearance.text("settings.folders.templates"), line: false) {
                if let template = context.state.currentTemplate {
                    SettingsValue(text: Text(verbatim: template.name))
                } else {
                    SettingsValue(text: appearance.text("settings.templates.none"), tone: \.inkTertiary)
                }
            }
        }
    }

    private func row(_ key: String, _ value: Text?) -> some View {
        FieldRow(label: appearance.text(key)) {
            if let value {
                SettingsValue(text: value)
            } else {
                SettingsValue(text: appearance.text(SettingsKeys.valueEmpty), tone: \.inkTertiary)
            }
        }
    }
}

struct KeyCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext

    var body: some View {
        let readings = context.readings.filter { !$0.info.listsAccounts }
        VStack(spacing: 0) {
            ForEach(readings) { reading in
                row(reading)
            }
        }
    }

    private func row(_ reading: IntegrationReading) -> some View {
        let flow = context.flow
        let failure = flow.actedOn == reading.info.id ? flow.failure : nil
        return FieldRow(label: appearance.text(reading.info.nameKey),
                           sub: failure.map { Text(verbatim: appearance.format("settings.failed.title", $0.line(appearance))) }) {
            ConnectionStatus(state: reading.state.connection, label: appearance.text(reading.state.key))
            if reading.state == .notConnected {
                TextButton(label: appearance.text("settings.action.connect"), kind: .accent, disabled: flow.busy) {
                    context.state.show(.service(reading.info.id))
                    flow.perform(reading.step, for: reading.info.id)
                }
            } else if !reading.inlets.isEmpty {
                ConfirmPill(
                    label: appearance.text("settings.contacts.remove"),
                    question: Text(verbatim: question(reading)),
                    yes: appearance.text("settings.contacts.remove"),
                    no: appearance.text("confirm.no"),
                    holdHint: appearance.text("settings.hold.remove"),
                    showsProgress: false,
                    onYes: {
                        flow.claim(reading.info.id)
                        Task { await flow.remove(reading.inlets.map(\.id)) }
                    }
                )
                .rowPill()
            }
        }
        .help(failure?.detail ?? "")
    }

    private func question(_ reading: IntegrationReading) -> String {
        [appearance.format("settings.disconnect.ask", appearance.string(reading.info.nameKey)),
         AccountBlock.waiting(reading.inlets.map(\.id), context: context, appearance: appearance)]
            .compactMap { $0 }.joined(separator: " ")
    }
}

struct AssistantSettingsCard: View {
    @Environment(\.appearance) private var appearance
    let state: SettingsState
    let privacy: AssistantPrivacy
    let conversation: ChatState

    private var categories: [PrivacyCategory] {
        PrivacyCategory.allCases.filter { conversation.availableCategories.contains($0) || !privacy.shares($0) }
    }

    var body: some View {
        VStack(spacing: 0) {
            FieldRow(label: appearance.text("settings.privacy.assistantOff")) {
                ToggleSwitch(isOn: Binding(get: { state.privacy.assistantOff }, set: { value in turnAssistant(off: value) }),
                             labelKey: "settings.privacy.assistantOff")
            }
            FieldRow(label: appearance.text("settings.privacy.chatFiles"), line: false) {
                ToggleSwitch(isOn: Binding(get: { state.privacy.chatFiles }, set: { value in state.updatePrivacy { $0.chatFiles = value } }),
                             labelKey: "settings.privacy.chatFiles")
            }
            BlockHead(key: "settings.privacy.categories")
            ForEach(Array(categories.enumerated()), id: \.element) { index, category in
                FieldRow(label: appearance.text(category.key), line: index < categories.count - 1) {
                    ToggleSwitch(isOn: Binding(get: { privacy.shares(category) }, set: { share(category, $0) }),
                                 labelKey: category.key)
                }
            }
            if !privacy.readable {
                BlockNotice(kind: .failure, title: appearance.text(SettingsKeys.failedUnknown), text: nil)
            }
        }
    }

    private func share(_ category: PrivacyCategory, _ shares: Bool) {
        do {
            try privacy.set(category, shares: shares)
        } catch {
            state.notify(SettingsKeys.failedUnknown, failed: true)
        }
    }

    private func turnAssistant(off: Bool) {
        state.updatePrivacy { $0.assistantOff = off }
        if off { conversation.stop() }
    }
}

struct AppearanceCard: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.narrowCard) private var narrow
    @Environment(\.session) private var session
    let state: SettingsState

    var body: some View {
        VStack(spacing: 0) {
            if narrow {
                ChoiceRow(
                    labelKey: "settings.appearance.label", current: state.appearance, choices: AppearanceChoice.allCases,
                    key: { $0.key }, pick: { state.setAppearance($0) })
            } else {
                FieldRow(label: appearance.text("settings.appearance.label")) {
                    SegmentedControl(
                        options: AppearanceChoice.allCases.map { SegmentOption(id: $0, label: appearance.text($0.key)) },
                        selection: Binding(get: { state.appearance }, set: { state.setAppearance($0) }))
                }
            }
            if narrow {
                ChoiceRow(
                    labelKey: "settings.gait.label", current: state.gait, choices: Gait.allCases,
                    key: Self.key, pick: use)
            } else {
                FieldRow(label: appearance.text("settings.gait.label")) {
                    SegmentedControl(
                        options: Gait.allCases.map { SegmentOption(id: $0, label: appearance.text(Self.key($0))) },
                        selection: Binding(get: { state.gait }, set: use))
                }
            }
            ChoiceRow(
                labelKey: "settings.start.label", line: false, current: state.destination, choices: StartDestination.allCases,
                key: { $0.key }, pick: { state.setDestination($0) })
        }
    }

    private func use(_ gait: Gait) {
        state.setGait(gait)
        session?.areas.use(gait: gait)
    }

    static func key(_ gait: Gait) -> String {
        switch gait {
        case .playful: "settings.gait.playful"
        case .sober: "settings.gait.sober"
        }
    }
}

struct ChoiceRow<Choice: Hashable>: View {
    @Environment(\.appearance) private var appearance
    let labelKey: String
    var line = true
    let current: Choice
    let choices: [Choice]
    let key: (Choice) -> String
    let pick: (Choice) -> Void

    var body: some View {
        FieldRow(label: appearance.text(labelKey), line: line) {
            ChoiceButton(label: appearance.text(key(current))) {
                choices.map { choice in
                    .row(MenuItem(id: key(choice), label: appearance.text(key(choice)),
                                  check: choice == current ? appearance.text(SettingsKeys.menuCheck) : nil) {
                        pick(choice)
                    })
                }
            }
        }
    }
}

extension AppearanceChoice {
    var scheme: ColorScheme? {
        switch self {
        case .light: .light
        case .dark: .dark
        case .system: nil
        }
    }

}

enum ForeignContent {
    static var panel: NSAppearance? { NSAppearance(named: .aqua) }
}

struct ContactCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext

    private var contacts: ContactState { context.inbox.contacts }

    private var directory: ContactSourceState { context.inbox.directory }

    private var sources: [ContactSource] {
        directory.feeds.map(\.source) + (context.inbox.accounts.isEmpty ? [] : [ContactSource.mail])
    }

    var body: some View {
        let suggested = context.inbox.senderSuggestions
        VStack(spacing: 0) {
            if !sources.isEmpty {
                BlockHead(key: "settings.contacts.sources")
                ForEach(Array(sources.enumerated()), id: \.element.id) { index, source in
                    FieldRow(label: appearance.text(source.kind.key),
                                sub: source.account.isEmpty ? nil : Text(verbatim: source.account), line: index < sources.count - 1) {
                        ToggleSwitch(isOn: Binding(get: { directory.isOn(source.id) }, set: { turn(source, $0) }), labelKey: source.kind.key)
                    }
                }
                BlockHead(key: "settings.contacts.saved")
            }
            ForEach(contacts.items) { contact in
                if contacts.editing == contact.id {
                    FieldRow(label: appearance.text("settings.contacts.name")) {
                        ValueField(text: Binding(get: { contact.name }, set: { contacts.edit(contact.id, name: $0) }),
                                   labelKey: "settings.contacts.name")
                    }
                    FieldRow(label: appearance.text("settings.contacts.address")) {
                        ValueField(text: Binding(get: { contact.address }, set: { contacts.edit(contact.id, address: $0) }),
                                   labelKey: "settings.contacts.address")
                    }
                    FieldRow(label: Text(verbatim: "")) {
                        TextButton(label: appearance.text("settings.contacts.done"), kind: .accent) { contacts.editing = nil }
                        TextButton(label: appearance.text("settings.contacts.remove"), kind: .signal) { notify(contacts.remove(contact.id)) }
                    }
                } else {
                    FieldRow(label: contact.name.isEmpty ? appearance.text("settings.contacts.unnamed") : Text(verbatim: contact.name),
                                sub: contact.address.isEmpty ? appearance.text("settings.contacts.noAddress") : Text(verbatim: contact.address)) {
                        TextButton(label: appearance.text("settings.contacts.edit")) { contacts.editing = contact.id }
                    }
                }
            }
            if !suggested.isEmpty {
                BlockNote(text: appearance.text("settings.contacts.suggested"))
                ForEach(Array(suggested.enumerated()), id: \.element.id) { index, item in
                    FieldRow(label: Text(verbatim: item.name.isEmpty ? item.address : item.name), sub: Text(verbatim: item.address),
                                line: index < suggested.count - 1) {
                        TextButton(label: appearance.text("settings.contacts.keep")) { notify(context.inbox.saveContact(item)) }
                    }
                }
            }
        }
    }

    private func turn(_ source: ContactSource, _ on: Bool) {
        do {
            try directory.set(source.id, on: on)
        } catch {
            context.state.notify(SettingsKeys.failedUnknown, failed: true)
            return
        }
        if on {
            Task {
                if await !directory.refresh() { context.state.notify(SettingsKeys.failedUnknown, failed: true) }
            }
        }
    }

    private func notify(_ kind: ToastKind) {
        context.state.notify(kind.key, name: kind.name)
    }
}

struct AboutCard: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.session) private var session

    var body: some View {
        VStack(spacing: 0) {
            FieldRow(label: appearance.text(SettingsLabel.version.key)) { SettingsValue(text: Text(verbatim: Self.version(appearance)), compact: true) }
            if let branch = Self.branch(appearance) {
                FieldRow(label: appearance.text(SettingsLabel.branch.key)) { SettingsValue(text: Text(verbatim: branch), compact: true) }
            }
            FieldRow(label: appearance.text(SettingsLabel.database.key), line: session != nil) {
                SettingsValue(text: Text(verbatim: Self.database(appearance)))
            }
            if let session {
                FieldRow(label: appearance.text("settings.system.releaseNotes"), line: false) {
                    TextButton(label: appearance.text("settings.system.releaseNotes.show")) { session.releaseNotes.show() }
                }
            }
        }
    }

    private static func version(_ appearance: Appearance) -> String {
        let info = Bundle.main
        let short = info.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let build = info.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return appearance.format("settings.system.version.format", short, build)
    }

    private static func branch(_ appearance: Appearance) -> String? {
        let info = Bundle.main
        guard let name = info.object(forInfoDictionaryKey: "ALFABranch") as? String, !name.isEmpty,
              let commit = info.object(forInfoDictionaryKey: "ALFACommit") as? String, !commit.isEmpty else { return nil }
        return appearance.format("settings.system.branch.format", name, commit)
    }

    private static func database(_ appearance: Appearance) -> String {
        guard let size = DatabaseStore.size() else { return appearance.string(SettingsKeys.valueEmpty) }
        return Format.bytes(size)
    }

    @MainActor
    static func copyDiagnosis(state: SettingsState, appearance: Appearance) {
        func line(_ label: SettingsLabel, _ value: String) -> String {
            appearance.format("settings.system.line", appearance.string(label.key), value)
        }
        var lines = [line(.version, version(appearance))]
        if let branch = branch(appearance) { lines.append(line(.branch, branch)) }
        lines.append(line(.database, database(appearance)))
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
        state.notify("settings.toast.copied")
    }
}

@MainActor
@Observable
final class AssistantPrivacy {
    private(set) var settings: PrivacySettings
    private(set) var readable: Bool

    @ObservationIgnored private let store: PrivacyStore

    init(store: PrivacyStore) {
        self.store = store
        (settings, readable) = store.current()
    }

    func shares(_ category: PrivacyCategory) -> Bool { settings.shares(category) }

    func set(_ category: PrivacyCategory, shares: Bool) throws {
        var next = settings
        if shares { next.disabled.remove(category) } else { next.disabled.insert(category) }
        try store.save(next)
        settings = next
        readable = true
    }
}
