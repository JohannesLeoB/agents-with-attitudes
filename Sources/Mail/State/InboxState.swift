import Foundation
import Hub
import Observation

@MainActor
@Observable
public final class InboxState {
    let mailbox: any MailboxPort
    let outboxPort: any OutboxPort
    public let contacts: ContactState
    public let directory: ContactSourceState

    public var accounts: [Connector] = []
    var folders: [Folder] = []
    public var selectedConnector: Connector.ID?
    public var selectedFolder: String?
    var summaries: [MessageSummary] = []
    var selectedMessage: String?
    public var filter: InboxFilter = .all
    public var formatting = false
    var query = ""
    public var typed = ""
    /// Addresses typed into a recipient field that are not a chip yet, per draft and field.
    var typedRecipients: [String: String] = [:]
    var crossHits: [MessageSummary] = []
    var crossConnector: Connector.ID?
    var crossQuery = ""
    var typeGeneration = 0
    public var unread: [Connector.ID: Int] = [:]
    var progressSerial = 0
    var mirroredDrafts: [Connector.ID: Set<String>] = [:]
    var goneDrafts: [Connector.ID: Set<String>] = [:]
    var outbox: [OutboxItem] = []
    var cards: [OpenMessage] = []
    var drafts: [OpenDraft] = []
    var stack: [CardRef] = []
    var front: CardRef?
    public internal(set) var opened = 0
    var parked: [Connector.ID: ParkedMailbox] = [:]
    var picked: [String] = []
    public var searchScope = MailSearchScope.all
    public var searching = false
    var purgeable = false
    public var overview = Overview()
    public var tiles = false
    public var tileHot: String?
    public var toast: Toast?
    public var planning: UUID?
    @ObservationIgnored var plannedMirrors: [OutboxItem.ID: (connector: Connector.ID, mirrorID: String)] = [:]
    var toastSerial = 0
    @ObservationIgnored var undoAction: (@MainActor () async -> Void)?
    @ObservationIgnored var retryAction: (@MainActor () async -> Void)?
    @ObservationIgnored var sendAfterSave: Set<UUID> = []
    @ObservationIgnored var draftWork: [UUID: Task<Void, Never>] = [:]
    @ObservationIgnored var editedWhileSaving: Set<UUID> = []
    @ObservationIgnored var heldSends: [UUID: Task<Void, Never>] = [:]
    @ObservationIgnored var autosaveSerials: [UUID: Int] = [:]
    @ObservationIgnored var autosaveTicking: Set<UUID> = []
    @ObservationIgnored var folderRefreshSerials: [String: Int] = [:]
    @ObservationIgnored var composing: Set<String> = []

    var phase: LoadPhase = .settled
    var searchContinuation: SearchContinuation?
    var searchTotal: Int?
    var mirrorSerial = 0
    var generation = 0
    @ObservationIgnored var eventTask: Task<Void, Never>?
    @ObservationIgnored var searchTask: Task<Void, Never>?
    @ObservationIgnored var reloadTask: Task<Void, Never>?
    @ObservationIgnored var pendingReloads: [(connector: Connector.ID, folder: String)] = []
    @ObservationIgnored var readSerials: [String: Int] = [:]

    let clock: @Sendable () -> Date
    let autosavePause: Duration
    let autosaveInterval: Duration
    let fixedHold: Duration
    let holdChoice: (@MainActor () -> Duration)?
    let signatures: @MainActor (Connector.ID) -> MailboxSignature?
    let quoteTexts: @MainActor () -> QuoteTexts
    let unsubscribePost: @Sendable (URL) async -> Bool

    public init(mailbox: any MailboxPort, outbox: any OutboxPort, contacts: ContactState,
                directory: ContactSourceState = ContactSourceState(),
                clock: @escaping @Sendable () -> Date = { Date() },
                signatures: @escaping @MainActor (Connector.ID) -> MailboxSignature? = { _ in nil },
                quoteTexts: @escaping @MainActor () -> QuoteTexts = { QuoteTexts() },
                autosavePause: Duration? = nil, autosaveInterval: Duration? = nil, sendHold: Duration = .zero,
                holdChoice: (@MainActor () -> Duration)? = nil,
                unsubscribePost: @escaping @Sendable (URL) async -> Bool = { _ in false }) {
        self.mailbox = mailbox
        self.outboxPort = outbox
        self.contacts = contacts
        self.directory = directory
        self.clock = clock
        self.signatures = signatures
        self.quoteTexts = quoteTexts
        self.autosavePause = autosavePause ?? AutosaveEngine.pause
        self.autosaveInterval = autosaveInterval ?? AutosaveEngine.interval
        self.fixedHold = sendHold
        self.holdChoice = holdChoice
        self.unsubscribePost = unsubscribePost
    }

    public var now: Date { clock() }

    public var sendHold: Duration { holdChoice?() ?? fixedHold }

    public var totalUnread: Int { unread.values.reduce(0, +) }

    public var selectedAccount: Connector? { accounts.first { $0.id == selectedConnector } }

    public func hasUnread(_ id: Connector.ID) -> Bool { (unread[id] ?? 0) > 0 }

    var sortedFolders: [Folder] {
        listedFolders.enumerated().sorted { left, right in
            let l = Self.rank(left.element.role), r = Self.rank(right.element.role)
            return l == r ? left.offset < right.offset : l < r
        }.map(\.element)
    }

    public var rows: [ListEntry] {
        listed(limit: Int.max).entries
    }

    public var listState: ListState {
        guard let account = selectedAccount else { return .notConnected(nil) }
        switch account.state {
        case .failed(let hint):
            return hint.text == Hint.signInExpiredText ? .signInExpired(account.id) : .failed(hint)
        case .connected, .working:
            break
        case .connecting:
            if summaries.isEmpty { return .loading }
        case .created, .keychainUnreadable:
            return .notConnected(account.id)
        }
        switch phase {
        case .loading: if summaries.isEmpty { return .loading }
        case .loadingMore: return .loadingMore
        case .failed(let hint):
            return hint.text == Hint.signInExpiredText ? .signInExpired(account.id) : .failed(hint)
        case .notConnected: return .notConnected(account.id)
        case .offline(let date): return .offline(lastSync: date)
        case .settled: break
        }
        let folder = selectedFolder ?? ""
        if crossActive { return hasRows ? .loaded : .emptySearch(query: typed, folder: folder) }
        if summaries.isEmpty {
            return query.isEmpty ? .empty(folder: folder) : .emptySearch(query: query, folder: folder)
        }
        if !hasRows { return localNeedle.isEmpty ? .noFilterMatch : .emptySearch(query: typed, folder: folder) }
        return .loaded
    }

    public func start() async {
        await refreshAccounts()
        if selectedConnector == nil { selectedConnector = accounts.first?.id }
        loadFoldersFromMailbox()
        refreshCounts()
        outbox = outboxPort.outbox
        notePlanned()
        restoreKeptDrafts()
        if eventTask == nil {
            let events = mailbox.events
            eventTask = Task { [weak self] in
                for await event in events {
                    guard let self else { return }
                    await self.handle(event)
                }
            }
        }
        await loadSelection()
    }

    func refreshAccounts() async {
        accounts = mailbox.accounts
        let known = Set(accounts.map(\.id))
        var dropped = parked.filter { !known.contains($0.key) }.values.flatMap(\.stack)
        parked = parked.filter { known.contains($0.key) }
        if let current = selectedConnector, !known.contains(current) {
            dropped += stack
            enter(accounts.first?.id, parking: false)
        }
        await prune(dropped)
    }

    func prune(_ dropped: [CardRef]) async {
        let known = Set(accounts.map(\.id))
        let gone = Set(dropped.compactMap { ref -> UUID? in
            if case .draft(let id) = ref { return id }
            return nil
        })
        let doomed = drafts.filter { gone.contains($0.id) || !known.contains($0.connector) }.map(\.id)
        for id in doomed {
            detach(.draft(id))
            unpark(.draft(id))
        }
        cards.removeAll { !known.contains($0.connector) }
        for id in doomed where draft(id)?.state == .edited { await save(id) }
        drafts.removeAll { doomed.contains($0.id) }
    }

    func enter(_ id: Connector.ID?, parking: Bool) {
        if parking, let current = selectedConnector {
            parked[current] = ParkedMailbox(stack: stack, front: front, message: selectedMessage)
        }
        let restored = id.flatMap { parked.removeValue(forKey: $0) } ?? ParkedMailbox()
        if id != selectedConnector {
            clearToast()
            filter = .all
            tileHot = nil
        }
        purgeable = id.map(mailbox.canPurge) ?? false
        searchTask?.cancel()
        generation += 1
        typeGeneration += 1
        selectedConnector = id
        stack = restored.stack
        front = restored.front
        selectedMessage = restored.message
        picked = []
        selectedFolder = nil
        query = ""
        typed = ""
        searching = false
        crossHits = []
        crossConnector = nil
        crossQuery = ""
        overview.open = false
        overview.hot = nil
        summaries = []
        searchContinuation = nil
        searchTotal = nil
        phase = .settled
        loadFoldersFromMailbox()
        if let id, let folder = selectedFolder {
            phase = .loading
            showCached(connector: id, folder: folder)
        }
    }

    private func showCached(connector: Connector.ID, folder: String) {
        let mine = generation
        Task { [weak self] in
            guard let self, let list = await self.read(connector, folder), mine == self.generation else { return }
            self.summaries = list
            self.mirrorSerial += 1
            if self.phase == .loading { self.phase = .settled }
        }
    }

    @discardableResult
    func swapAccount(_ id: Connector.ID) -> Bool {
        guard id != selectedConnector, accounts.contains(where: { $0.id == id }) else { return false }
        enter(id, parking: true)
        return true
    }

    public func selectAccount(_ id: Connector.ID) async {
        guard swapAccount(id) else { return }
        await loadSelection()
    }

    public func selectFolder(_ id: String) async {
        guard selectedConnector != nil else { return }
        if id != selectedFolder { summaries = [] }
        selectedFolder = id
        query = ""
        typed = ""
        filter = .all
        picked = []
        await loadSelection()
    }

    public func setFilter(_ value: InboxFilter) {
        filter = value
    }

    public func refreshFolders() async {
        guard let connector = selectedConnector else { return }
        let mine = generation
        await outboxPort.retryPendingDeletes()
        do {
            try await mailbox.refreshFolders(connector)
        } catch {
            guard mine == generation else { return }
            phase = .failed(Self.hint(error))
            return
        }
        guard mine == generation else { return }
        loadFoldersFromMailbox()
    }

    public func refreshOthers() async {
        for connector in accounts.map(\.id) where connector != selectedConnector {
            try? await mailbox.refreshFolders(connector)
            if let inbox = mailbox.folders(connector).first(where: { $0.role == .inbox })?.id {
                try? await mailbox.refresh(connector, folder: inbox)
            }
        }
        refreshCounts()
    }

    public func ranges(_ connector: Connector.ID) -> [MailboxRange] {
        mailbox.ranges(connector)
    }

    public func inboxOnly(_ connector: Connector.ID) -> Bool {
        mailbox.inboxOnly(connector)
    }

    public var folderActions: Bool {
        !(selectedConnector.map(inboxOnly) ?? false)
    }

    public func rangeChanged(_ connector: Connector.ID) async {
        let watching = connector == selectedConnector
        let mine = generation
        if watching { phase = .loading }
        await mailbox.rangeChanged(connector)
        guard watching, mine == generation else { return }
        if phase == .loading { phase = .settled }
        if let folder = selectedFolder { await reloadNow(connector: connector, folder: folder) }
    }

    func fail(_ error: HubFailure, connector: Connector.ID, folder: String) {
        let hint = Self.hint(error)
        if case .notConnected = error {
            phase = .notConnected
        } else if hint.text == MessageTextKey.offline.rawValue {
            phase = .offline(mailbox.lastSync(connector, folder: folder))
        } else {
            phase = .failed(hint)
        }
    }

    func fetchFolders(_ connector: Connector.ID) async {
        let mine = generation
        do {
            try await mailbox.refreshFolders(connector)
            guard mine == generation else { return }
            loadFoldersFromMailbox()
        } catch {
            guard mine == generation else { return }
            fail(error, connector: connector, folder: selectedFolder ?? "")
        }
    }

    public func loadSelection() async {
        guard let connector = selectedConnector else { return }
        if folders.isEmpty {
            await fetchFolders(connector)
            if folders.isEmpty { return }
        }
        if selectedFolder == nil { selectedFolder = defaultFolder }
        guard let folder = selectedFolder else { return }
        if Folder.queues(folder) {
            showOutbox()
            return
        }
        generation += 1
        let mine = generation
        phase = .loading
        if query.isEmpty, let list = await read(connector, folder), mine == generation {
            summaries = list
            mirrorSerial += 1
        }
        await checkPurge()
        guard mine == generation else { return }
        await fetch(connector: connector, folder: folder, query: query.isEmpty ? nil : query, generation: mine)
    }

    func fetch(connector: Connector.ID, folder: String, query: String?, generation mine: Int) async {
        do {
            if let query {
                let page = try await mailbox.search(connector, folder: folder, query: query, scope: scope, continuation: nil)
                guard mine == generation else { return }
                summaries = page.messages
                searchContinuation = page.continuation
                searchTotal = page.total
                if !page.skipped.isEmpty { post(.searchPartial) }
            } else {
                try await mailbox.refresh(connector, folder: folder)
                guard mine == generation else { return }
                let list = await read(connector, folder)
                guard mine == generation else { return }
                if let list { summaries = list }
                searchContinuation = nil
                searchTotal = nil
            }
            phase = .settled
        } catch {
            guard mine == generation else { return }
            fail(error, connector: connector, folder: folder)
        }
    }

    func loadFoldersFromMailbox() {
        guard let connector = selectedConnector else {
            folders = []
            return
        }
        folders = mailbox.folders(connector)
        if selectedFolder == nil { selectedFolder = defaultFolder }
        refreshCounts()
    }

    func refreshCounts() {
        var counts: [Connector.ID: Int] = [:]
        for account in accounts { counts[account.id] = mailbox.unreadCount(account.id) }
        unread = counts
        mirroredDrafts = Dictionary(accounts.map { ($0.id, mailbox.draftIDs($0.id)) }, uniquingKeysWith: { first, _ in first })
        goneDrafts = goneDrafts.reduce(into: [:]) { result, entry in
            let kept = entry.value.intersection(mirroredDrafts[entry.key] ?? [])
            if !kept.isEmpty { result[entry.key] = kept }
        }
    }

    func handle(_ event: MailboxEvent) async {
        switch event {
        case .accountsChanged:
            let before = selectedConnector
            let reachable = selectedAccount?.state.isConnected ?? true
            await refreshAccounts()
            refreshCounts()
            if selectedConnector != before, selectedConnector != nil {
                await loadSelection()
            } else if !reachable, selectedAccount?.state.isConnected == true {
                await loadSelection()
            }
            await checkPurge()
        case .foldersChanged(let connector):
            if connector == selectedConnector { loadFoldersFromMailbox() }
        case .messagesChanged(let connector, let folder):
            scheduleReload(connector: connector, folder: folder)
            refreshCounts()
        case .mailArrived(let connector, _):
            if let folder = selectedFolder, connector == selectedConnector,
               folders.first(where: { $0.id == folder })?.role == .inbox {
                scheduleReload(connector: connector, folder: folder)
            }
            refreshCounts()
        case .progress(let connector, let folder):
            if connector == selectedConnector, folder == selectedFolder { progressSerial += 1 }
        case .outboxChanged:
            await outboxChanged()
        case .sentCopyFailed(_, let hint):
            post(.sentCopyFailed(full: hint.text == MessageTextKey.mailboxFull.rawValue))
        case .refused(let connector, _):
            if connector == selectedConnector { post(.mirrorRefused) }
        case .syncFailed(let connector, let hint):
            guard connector == selectedConnector, phase == .settled else { return }
            if hint.text == MessageTextKey.offline.rawValue, let folder = selectedFolder {
                phase = .offline(mailbox.lastSync(connector, folder: folder))
            } else {
                phase = .failed(hint)
            }
        case .syncFinished(let connector):
            guard connector == selectedConnector else { return }
            switch phase {
            case .failed, .offline: await loadSelection()
            default: break
            }
        }
    }

    func scheduleReload(connector: Connector.ID, folder: String) {
        guard wantsReload(connector: connector, folder: folder) else { return }
        if !pendingReloads.contains(where: { $0.connector == connector && $0.folder == folder }) {
            pendingReloads.append((connector, folder))
        }
        guard reloadTask == nil else { return }
        reloadTask = Task { [weak self] in await self?.drainReloads() }
    }

    private func drainReloads() async {
        while !pendingReloads.isEmpty {
            let batch = pendingReloads
            pendingReloads = []
            for item in batch { await reloadNow(connector: item.connector, folder: item.folder) }
            try? await Task.sleep(for: MirrorEngine.reloadInterval)
        }
        reloadTask = nil
    }

    private func wantsReload(connector: Connector.ID, folder: String) -> Bool {
        showsMirror(connector: connector, folder: folder) || cards.contains { $0.connector == connector }
    }

    private func showsMirror(connector: Connector.ID, folder: String) -> Bool {
        connector == selectedConnector && folder == selectedFolder && query.isEmpty
    }

    func reloadNow(connector: Connector.ID, folder: String) async {
        guard wantsReload(connector: connector, folder: folder), let list = await read(connector, folder) else { return }
        if showsMirror(connector: connector, folder: folder) {
            summaries = list
            mirrorSerial += 1
        }
        refreshCards(connector: connector, from: list)
    }

    func read(_ connector: Connector.ID, _ folder: String) async -> [MessageSummary]? {
        let key = connector + "\n" + folder
        let mine = (readSerials[key] ?? 0) + 1
        readSerials[key] = mine
        let list = await mailbox.cached(connector, folder: folder)
        return readSerials[key] == mine ? list : nil
    }

    func refreshCards(connector: Connector.ID, from list: [MessageSummary]) {
        guard cards.contains(where: { $0.connector == connector }) else { return }
        let mirror = Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for index in cards.indices where cards[index].connector == connector {
            if let fresh = mirror[cards[index].id] { cards[index].summary = fresh }
        }
    }

    static func hint(_ error: HubFailure) -> Hint {
        switch error {
        case .provider(let hint): hint
        case .notConnected(let id): Hint(text: MessageTextKey.notConnected.rawValue, detail: id)
        case .capabilityMissing(let id, _): Hint(text: MessageTextKey.capabilityMissing.rawValue, detail: id)
        }
    }

    static func rank(_ role: FolderRole) -> Int {
        switch role {
        case .inbox: 0
        case .starred: 1
        case .sent: 2
        case .drafts: 3
        case .later: 4
        case .outbox: 5
        case .all: 6
        case .archive: 7
        case .spam: 8
        case .trash: 9
        case .other: 10
        }
    }

    var defaultFolder: String? {
        sortedFolders.first { $0.role == .inbox }?.id ?? sortedFolders.first?.id
    }

    func unpark(_ ref: CardRef, from connector: Connector.ID? = nil) {
        for key in connector.map({ [$0] }) ?? Array(parked.keys) {
            parked[key]?.stack.removeAll { $0 == ref }
            if parked[key]?.front == ref { parked[key]?.front = parked[key]?.stack.last }
        }
    }

    public var currentFolder: Folder? {
        listedFolders.first { $0.id == selectedFolder }
    }

    var listedFolders: [Folder] {
        folders + (hasPlanned ? [Folder(id: Folder.laterID, name: "", role: .later)] : [])
            + (hasUnsent ? [Folder(id: Folder.outboxID, name: "", role: .outbox)] : [])
    }
}
