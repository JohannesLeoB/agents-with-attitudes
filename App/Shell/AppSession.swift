import AppKit
import Assistant
import Chrome
import Core
import Design
import Foundation
import Hub
import Mail
import Observation
import Project
import Shell
import Stash
import SwiftUI

@MainActor
@Observable
final class AppSession {
    let assembly: Assembly
    let desk: DeskState
    let areas: AreaBoard
    @ObservationIgnored private let bundled: AreaDirectory
    var panes: [String: any Pane] = [:]
    private(set) var syncing = false
    private(set) var booted = false
    var assistantUnseen = false
    private(set) var assistantGrowth = 0
    var mailboxSwitching = false
    private(set) var toastLane = LaneKind.trailing
    @ObservationIgnored private var actionLane = LaneKind.trailing
    @ObservationIgnored private var watcher: Task<Void, Never>?
    @ObservationIgnored private var arrivals: Task<Void, Never>?
    let attention: any AttentionPort
    let lock: LockState
    let shield: WindowShield
    let redo = RedoWatch()
    let releaseNotes: ReleaseNoteState
    let search = GlobalSearch()
    @ObservationIgnored private var shelved: Set<String> = []
    @ObservationIgnored var orbMood: OrbMood?

    init(assembly: Assembly, directory: AreaDirectory, defaults: UserDefaults = .standard, attention: any AttentionPort = AttentionClient()) {
        self.assembly = assembly
        self.attention = attention
        bundled = directory
        releaseNotes = ReleaseNoteState(store: ReleaseNoteStore(defaults: defaults))
        let areas = AreaBoard(store: AreaStore(folder: assembly.directory), diy: assembly.stash, defaults: defaults)
        areas.configure = { [assembly] shelf in Self.equip(shelf, assembly: assembly) }
        self.areas = areas
        let store = ShellStore(defaults: defaults)
        let measure = Measure()
        let desk = DeskState(
            directory: areas.directory(directory), measure: measure, window: measure.windowMin, snapshot: store.load(),
            startID: assembly.settings.destination.appID)
        desk.onChange = { store.save($0) }
        self.desk = desk
        lock = LockState(port: UnlockClient(), on: assembly.settings.lockOn, pause: Self.pause(assembly.settings.lockDelay),
                         reason: String(localized: String.LocalizationValue("shell.lock.reason")),
                         resigned: NSApplication.didResignActiveNotification, became: NSApplication.didBecomeActiveNotification)
        shield = WindowShield(lock: lock)
        shelved = connectedConnectors
        panes["mail"] = InboxPane(session: self)
        panes[Assembly.assistantArea] = AssistantPane(session: self)
        panes["settings"] = SettingsPane.make(assembly: assembly, desk: desk, areas: areas, lock: lock)
        panes["projects"] = ProjectsPane(projects: assembly.projects, folders: assembly.folders, form: assembly.form, desk: desk,
                                         reveal: { [desk] in desk.reveal(.trailing) },
                                         openSettings: { [weak self] in self?.openSettingsCard(.section(.projectFolder)) })
        panes["draws"] = DrawsPane(draws: assembly.draws, folders: assembly.folders, desk: desk,
                                   mail: { [weak self] subject, body, file in self?.draftMail(subject: subject, body: body, file: file) ?? false },
                                   canMail: { [weak self] in self?.inbox.selectedConnector != nil }, drag: DrawsDrag())
        for (id, pane) in panes { desk.limit(id, pane.limits) }
        let drawsPack = assembly.draws.setup.words.pack
        assembly.packAdapter?.alsoPacks = { [weak self] in
            guard let self, self.panes[self.desk.currentID] is DrawsPane, !drawsPack.isEmpty else { return [] }
            return [drawsPack]
        }
        mountAreas()
        areas.changed = { [weak self] in self?.areasChanged() }
        lock.launch()
        releaseNotes.launch()
        search.quick = { [weak self] in self?.quickFind($0) ?? [] }
        search.slow = { [weak self] text in await self?.slowFind(text) ?? [] }
        assembly.projects.cartLine = { [weak self] item in self?.cartLine(item) }
        assembly.conversation.located = { [weak self] file in self?.locate(file) }
    }

    static func live() throws -> AppSession {
        do {
            let assembly = try Assembly(openBrowser: { url in await MainActor.run { NSWorkspace.shared.open(url) } })
            return AppSession(assembly: assembly, directory: try ShellResources(bundle: .main).directory)
        } catch {
            Log.lifecycle.error("\(String(describing: error))")
            throw error
        }
    }

    var settings: SettingsState { assembly.settings }

    var inbox: InboxState { assembly.inbox }

    var syncFailed: Bool {
        switch inbox.listState {
        case .failed, .offline, .signInExpired: true
        default: false
        }
    }

    var stackEmpty: Bool { panes[desk.currentID]?.stackEmpty ?? false }

    var stackReport: Bool? { booted ? stackEmpty : nil }

    var toast: AnyView? {
        if conversation.note != nil { return AnyView(AssistantToast(conversation: conversation)) }
        return panes[desk.currentID]?.toast
    }

    func act(at x: Double) {
        actionLane = desk.measure.lane(at: x, desk.widths)
    }

    func assistantClosed() {
        for case let pane as StashPane in panes.values { pane.shelf.clearPicked() }
    }

    func areaShown() {
        (panes[desk.currentID] as? StashPane)?.shelf.activate()
    }

    func areasChanged() {
        let next = areas.directory(bundled)
        if let current = desk.current, current.kind == AreaBoard.kind, !next.entries(kind: AreaBoard.kind).contains(where: { $0.id == current.id }) {
            desk.select(AreaBoard.diy)
        }
        mountAreas()
        desk.adopt(next)
    }

    private func mountAreas() {
        for (id, shelf) in areas.shelves where (panes[id] as? StashPane)?.shelf !== shelf {
            let pane = StashPane(shelf: shelf, areas: areas, openSettings: { [weak self] in self?.openSettingsCard(.area(id)) },
                                 openDatasetSettings: { [weak self] in self?.openSettingsCard(.dataset(area: id, dataset: $0)) },
                                 openConnections: { [weak self] in self?.openSettingsCard(.service(AirtableDatasetAdapter.kind)) })
            panes[id] = pane
            shelf.reveal = { [desk] strong in strong ? desk.unfold(.trailing) : desk.reveal(.trailing) }
            desk.limit(id, pane.limits)
        }
        for id in panes.keys where panes[id] is StashPane && areas.shelves[id] == nil {
            panes[id] = nil
        }
    }

    func toastArrived(_ source: ToastSource) {
        toastLane = actionLane
        if source != .assistant, conversation.note != nil { conversation.dismiss() }
        if source != .mail, let toast = inbox.toast { inbox.dismissToast(toast.serial) }
        if source != .settings, settings.toast != nil { settings.dismissToast() }
    }

    private var connectedConnectors: Set<String> {
        Set(assembly.connections.setup.connectors.filter { $0.state.isConnected }.map { connector in
            connector.id + "|" + connector.capabilities.map(\.rawValue).sorted().joined(separator: ",")
        })
    }

    func start() async {
        guard watcher == nil else { return }
        let changes = assembly.connections.access.events
        watcher = Task { [weak self] in
            for await event in changes {
                switch event {
                case .connectorChanged: self?.reshelveIfChanged()
                case .connectorRemoved(let id):
                    self?.settings.forget(id)
                    self?.reshelveIfChanged()
                default: break
                }
            }
        }
        Task { [attention] in await attention.prepare() }
        let mailEvents = assembly.mailEvents.stream
        arrivals = Task { [weak self] in
            for await event in mailEvents {
                if case .mailArrived(_, let count) = event { await self?.announce(arrivals: count) }
            }
        }
        await inbox.start()
        booted = true
    }

    func sync() async {
        guard !syncing else { return }
        syncing = true
        await inbox.refreshFolders()
        await inbox.loadSelection()
        await inbox.refreshOthers()
        await inbox.directory.refresh()
        syncing = false
    }

    static func pause(_ delay: LockDelay) -> LockPause {
        switch delay {
        case .immediately: .immediately
        case .minute1: .oneMinute
        case .minutes5: .fiveMinutes
        case .minutes15: .fifteenMinutes
        }
    }

    var lockInitials: String { Initials.avatar(code: settings.profile.code, name: settings.profile.name) }

    func followLockSettings() {
        lock.configure(on: settings.lockOn, pause: Self.pause(settings.lockDelay))
    }

    private func reshelveIfChanged() {
        let now = connectedConnectors
        guard now != shelved else { return }
        shelved = now
        assembly.reshelve()
    }
}

private struct SessionKey: EnvironmentKey {
    static let defaultValue: AppSession? = nil
}

extension EnvironmentValues {
    var session: AppSession? {
        get { self[SessionKey.self] }
        set { self[SessionKey.self] = newValue }
    }
}

struct ResourcesMissing: Error {
    let underlying: any Error
}

struct ShellResources {
    static let directoryName = "areas"

    let directory: AreaDirectory

    init(bundle: Bundle) throws {
        do {
            directory = try AreaDirectory(data: BundleResourceStore(bundle: bundle).data(forResource: Self.directoryName, withExtension: "json"))
        } catch {
            throw ResourcesMissing(underlying: error)
        }
    }
}

extension AppSession {
    var conversation: ChatState { assembly.conversation }

    var assistantOff: Bool { settings.privacy.assistantOff }

    var assistantFiles: Bool { !assistantOff && settings.privacy.chatFiles }

    var claudeFailed: Bool {
        let claude = assembly.connections.setup.connectors.filter { $0.provider == ClaudeCredential.provider }
        return claude.isEmpty || claude.contains { LinkState($0.state) == .failed }
    }

    var assistantHintKey: String {
        if claudeFailed { return "shell.assistantPanel.failed" }
        if panes[desk.currentID] is InboxPane && stackEmpty { return "shell.assistantPanel.noMessage" }
        return "shell.assistantPanel.idle"
    }

    var assistantOffersSettings: Bool { !(panes[desk.currentID] is SettingsPane) }

    func seeAssistant() {
        assistantUnseen = false
        conversation.load()
        conversation.offer(panes[desk.currentID]?.mention)
    }

    func askAssistant() {
        let conversation = conversation
        let choices = settings.privacy
        guard !choices.assistantOff, conversation.canSend else { return }
        let profile = settings.profile
        let brief = assistantBrief
        let area = desk.currentID
        Task { answered(await conversation.send(choices: choices, profile: profile, brief: brief, area: area)) }
    }

    func askProposal(_ text: String) {
        let conversation = conversation
        let choices = settings.privacy
        guard !choices.assistantOff else { return }
        let profile = settings.profile
        let brief = assistantBrief
        let area = desk.currentID
        Task { answered(await conversation.ask(text, choices: choices, profile: profile, brief: brief, area: area)) }
    }

    var assistantBrief: AreaBrief? {
        let touched = conversation.touched
        if desk.currentID == Assembly.assistantArea || touched.contains(where: { $0.kind == .project || $0.kind == .dataset }) {
            return Self.brief(for: touched)
        }
        return panes[desk.currentID]?.brief
    }

    static func brief(for mentions: [Mention]) -> AreaBrief? {
        guard let first = mentions.first(where: { $0.kind == .project || $0.kind == .dataset }) else { return nil }
        return first.kind == .project
            ? AreaBrief(role: "assistant.role.project", name: first.name,
                        kits: [.notes, .mail, .calendar, .contacts, .files, .projects, .time, .estimate, .draws, .workbench])
            : AreaBrief(role: "assistant.role.stash", name: first.name, kits: [.notes, .stock, .workbench])
    }

    func openAssistantArea() {
        if desk.assistantOpen { assistantGrowth += 1 }
        desk.select(Assembly.assistantArea)
    }

    func startConversation() {
        conversation.startNew()
    }

    func decideStock(_ change: StockChange, _ decision: ProposalDecision) {
        switch decision {
        case .confirm: Task { await conversation.confirm(change) }
        case .revise(let ask): conversation.revise(change, ask: ask)
        case .cancel: conversation.cancel(change)
        case .open: break
        }
    }

    func settleProposal(_ proposal: Proposal, _ decision: ProposalDecision) {
        switch decision {
        case .confirm: Task { await conversation.confirm(proposal) }
        case .revise(let ask): conversation.revise(proposal, ask: ask)
        case .cancel: conversation.cancel(proposal)
        case .open:
            switch proposal.action {
            case .formFill(let fill): NSWorkspace.shared.open(assembly.attachments.url(for: fill.file))
            case .shippingLabel(let label): if let url = URL(string: label.link) { NSWorkspace.shared.open(url) }
            default: break
            }
        }
    }

    func retryAssistant() {
        let conversation = conversation
        let choices = settings.privacy
        guard !choices.assistantOff else { return }
        let profile = settings.profile
        let brief = assistantBrief
        Task { answered(await conversation.retry(choices: choices, profile: profile, brief: brief)) }
    }

    func answerURL(_ file: AnswerFile) -> URL? {
        switch file.place {
        case .earth(let path): try? assembly.shelf.files.url(path)
        case .attachment(let ref): assembly.attachments.url(for: ref)
        }
    }

    func preview(_ file: AnswerFile) {
        conversation.preview = file
        if desk.currentID != Assembly.assistantArea {
            if desk.assistantOpen { assistantGrowth += 1 }
            desk.select(Assembly.assistantArea)
        }
        desk.unfold(.trailing)
    }

    var answerProject: String? {
        guard let key = conversation.touched.first(where: { $0.kind == .project })?.key else { return nil }
        return assembly.projects.projects.first { $0.number == key || $0.id == key }?.id
    }

    func openInProjects() {
        guard let id = answerProject else { return }
        desk.select("projects")
        assembly.projects.select(id)
    }

    func rephraseAssistant() {
        let conversation = conversation
        let choices = settings.privacy
        guard !choices.assistantOff else { return }
        let profile = settings.profile
        let brief = assistantBrief
        Task { answered(await conversation.rephrase(choices: choices, profile: profile, brief: brief)) }
    }

    func rateAnswer(_ turn: ConversationTurn, _ feedback: Feedback) {
        conversation.rate(turn.id, feedback)
        let texts = Appearance(dark: false, still: true)
        let reason = texts.string(AssistantFeedback.key(feedback))
        let excerpt = String(ProseEngine.plain(turn.text).prefix(Tokens.Count.feedbackExcerpt))
        let now = Date()
        let fact = texts.format("shell.assistantFeedback.memoryFact", reason, conversation.current?.title ?? "",
                                Format.day(now, locale: texts.locale, time: false), excerpt)
        let name = texts.format("shell.assistantFeedback.memoryName", reason, Format.day(now, locale: texts.locale, time: true))
        do {
            _ = try assembly.shelf.memory.remember(name, fact: fact)
        } catch {
            Log.failure("FeedbackUnsaved", detail: String(describing: error))
        }
    }

    func attachToAssistant() {
        guard assistantFiles else { return }
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK else { return }
        let conversation = conversation
        let urls = panel.urls
        Task { await conversation.attach(urls) }
    }

    func openAssistantSettings() {
        openSettingsCard(.section(.assistant))
    }

    func openClaudeSettings() {
        guard let card = assembly.catalog.info(forProvider: ClaudeCredential.provider)?.id else {
            desk.select("settings")
            return
        }
        openSettingsCard(.service(card))
    }

    private func answered(_ complete: Bool) {
        if complete && !desk.assistantOpen { assistantUnseen = true }
    }
}

extension AppSession {
    func announce(arrivals count: Int) async {
        let title = count == 1
            ? String(localized: String.LocalizationValue("shell.attention.newMail.one"))
            : PlaceholderEngine.fill(String(localized: String.LocalizationValue("shell.attention.newMail.many")), [String(count)])
        await attention.announce(title: title)
    }
}

enum ToastSource {
    case assistant
    case mail
    case settings
}

struct HintPreference: PreferenceKey {
    struct Hint: Equatable {
        let key: String
        let point: CGPoint
    }

    static let defaultValue: Hint? = nil

    static func reduce(value: inout Hint?, nextValue: () -> Hint?) {
        value = value ?? nextValue()
    }
}
