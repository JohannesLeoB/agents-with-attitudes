import Airtable
import Assistant
import Chrome
import ClickUp
import Clockodo
import Core
import Draws
import Estimate
import Foundation
import Google
import Hub
import Mail
import Microsoft
import Observation
import Project
import Sevdesk
import Shell
import Shipping
import Stash
import Storage

@MainActor
final class Assembly {
    static let legacyHubFile = "hub.sqlite"
    static let attachmentsFolder = "attachments"
    static let assistantArea = "assistant"
    static let localPerson = Person(id: "local", name: "local")
    static let cadences: [Capability: Cadence] = [.mail: .push]
    static let companySeeds: [(CompanyEntry, String)] = [
        (.address, "company.address"), (.phone, "company.phone"), (.web, "company.web"), (.mail, "company.mail.projects"),
    ]

    let directory: URL
    let database: SQLiteStore
    let settingStore: SettingStore
    let settings: SettingsState
    let keychain: any KeychainPort
    let catalog: ConnectorCatalogStore
    let connections: Connections
    let inbox: InboxState
    let mailEvents: Broadcast<MailboxEvent>
    let receipts: ReceiptStore
    let conversationStore: ConversationStore
    let privacyStore: PrivacyStore
    let conversationEngine: ConversationEngine
    let chat: ChatState
    let usage: UsageState
    let models: ModelChoiceState
    let shelf: ToolShelf
    private(set) var articles: ArticleStore?
    let toolCounts = ToolCounts()
    let stash: DatasetShelf?
    let stashFailed: Bool
    let packAdapter: StashPackAdapter
    let roots: DriveRootStore
    let folders: FolderConnectorState
    let projects: ProjectsState
    let form: ProjectFormState
    let projectTasks: ProjectTasksState
    let projectTime: ProjectTimeState
    let projectInbox: InboxProjectAdapter
    let projectMessages: ProjectMessagesState
    let draws: DrawsState
    let checkout: CheckoutState
    let laneSections: LaneSections
    let attachments: ChatUploadStore

    struct Seed {
        let directory: URL
        let database: SQLiteStore
        let settingStore: SettingStore
        let settings: SettingsState
        let keychain: any KeychainPort
        let connections: Connections
        let inbox: InboxState
        let events: Broadcast<MailboxEvent>
        let receipts: ReceiptStore
        let stash: DatasetShelf?
        var stashFailed = false
        let roots: DriveRootStore
        let http: URLSession
        let models: ServerModels
        var conversations: @Sendable () -> URL = { EarthFolderStore.room(EarthFolderStore.assistant) }
        var earth: @Sendable () -> URL = { EarthFolderStore.folder() }
        var provider: (any ConversationPort)?
        var suite: String?
    }

    convenience init(openBrowser: @escaping @Sendable (URL) async -> Bool) throws {
        let directory = AppFolders.support
        let database = try DatabaseStore.open(in: directory)
        let defaults = UserDefaults.standard
        do {
            try LegacyImportStore(database: database, defaults: defaults, legacyFile: directory.appendingPathComponent(Self.legacyHubFile)).run()
        } catch {
            Log.failure("LegacyUnimported", detail: String(describing: error))
        }
        let settingStore = SettingStore(database: database)
        let settings = try SettingsState(settings: settingStore, templates: TemplateStore())
        for (entry, key) in Self.companySeeds { settings.seedCompany(entry, CompanyValuesStore.valueOrEmpty(key)) }
        let keychain = KeychainStore()
        let catalog = ConnectorCatalogStore.standard
        let http = URLSession.shared
        let models = ServerModels(http: http)
        let drive = DriveConfigStore.load(in: directory)
        let roots = DriveRootStore(settings: settingStore, configured: drive.projectsRoot)
        let configuration = Configuration(
            person: Self.localPerson, company: CompanySetup(),
            providers: Self.providers(directory: directory, catalog: catalog, http: http, models: models,
                                      roots: roots, drive: drive,
                                      database: database,
                                      openBrowser: openBrowser),
            keychain: keychain, cadence: TimerCadence(), cost: CostStore(database: database), catalog: Self.ports(),
            cadences: Self.cadences,
            writeFailed: { [settings] what, error in
                Log.failure("ConnectorWrite", detail: what + ": " + String(describing: error))
                settings.fail(what + ": " + error.localizedDescription)
            })
        let connections = try Connections.make(configuration, database: database)

        let events = Broadcast<MailboxEvent>()
        let outbox = OutboxStore(access: connections.access, database: database, events: events)
        let mailbox = MailboxStore(access: connections.access, database: database, outbox: outbox, events: events,
                                   range: { [settings] connector in settings.range(connector) },
                                   names: { [settings] connector in
                                       SenderNames(chosen: settings.mailboxName(connector), profile: settings.profile.name)
                                   },
                                   serverCopy: { [settings] connector in settings.serverCopy(connector) },
                                   attachmentDirectory: directory,
                                   attachmentSettings: { [settings] in settings.mailStore },
                                   attachmentRenew: { [settings] bookmark in
                                       do { try settings.setStoreFolder(bookmark) } catch { settings.fail(error.localizedDescription) }
                                   })
        let inbox = InboxState(mailbox: mailbox, outbox: outbox, contacts: ContactState(book: ContactStore(defaults: defaults)),
                               directory: ContactSourceState(settings: settingStore),
                               signatures: { [settings] connector in settings.signature(connector) },
                               quoteTexts: Self.quoteTexts,
                               holdChoice: { [settings] in .seconds(settings.undoSend.seconds) },
                               unsubscribePost: UnsubscribeClient.post)

        let receipts = ReceiptStore(database: database)
        do { try receipts.adopt(legacy: defaults) } catch { Log.failure("ReceiptsUnadopted", detail: String(describing: error)) }
        do { try PackStore.moveRenamed(root: AppPaths.packsDir) } catch { Log.failure("PacksUnmoved", detail: String(describing: error)) }
        GroupIcons.load(Bundle.main.url(forResource: "stash_groups", withExtension: "json"))
        var stash: DatasetShelf?
        do { stash = try DatasetShelf() } catch { Log.failure("StashUnopened", detail: String(describing: error)) }
        try self.init(Seed(directory: directory, database: database, settingStore: settingStore, settings: settings, keychain: keychain,
                           connections: connections, inbox: inbox, events: events, receipts: receipts, stash: stash, stashFailed: stash == nil,
                           roots: roots, http: http, models: models))
    }

    init(_ seed: Seed) throws {
        let database = seed.database
        let directory = seed.directory
        let settingStore = seed.settingStore
        let settings = seed.settings
        let connections = seed.connections
        let keychain = seed.keychain
        let http = seed.http
        let person = Self.localPerson
        let receipts = seed.receipts
        roots = seed.roots

        let text = TextStore()
        let credential = ClaudeCredential(setup: connections.setup, keychain: keychain)
        let attachments = ChatUploadStore(root: directory.appendingPathComponent(Self.attachmentsFolder, isDirectory: true))
        let usageStore = ClaudeUsageStore(database: database)
        let claudeKeys = ClaudeKeyStore(credential: credential)
        let claude = ClaudeClient(keys: claudeKeys, http: http, attachments: attachments, usage: usageStore, models: seed.models)
        let stash = seed.stash
        self.stash = stash
        stashFailed = seed.stashFailed
        let packs = StashPackAdapter(home: stash)
        packAdapter = packs
        let stock = StashStockAdapter(home: stash)
        let drawsTools = DrawsToolAdapter()
        let conversationStore = ConversationStore(folder: seed.conversations)
        conversationStore.adopt(SQLiteMessageStore(database: database, userID: person.id), area: Self.assistantArea)
        let folders = FolderConnectorState(store: FolderConnectorStore(settings: settingStore))
        let projects = ProjectsState(connectors: { [folders] in folders.port.map { [$0] } ?? [] },
                                     orderStore: ProjectOrderStore(defaults: seed.suite.flatMap(UserDefaults.init(suiteName:)) ?? .standard))
        let skills = SkillStore(earth: seed.earth)
        let memory = MemoryStore(earth: seed.earth)
        skills.prepare()
        memory.prepare()
        let form = ProjectFormState(store: ProjectFormStore(settings: settingStore, preset: Bundle.main.url(forResource: "project_form", withExtension: "json")))
        projects.needs = { [form] in form.form.complete }
        let projectList = ProjectListAdapter(state: projects, form: form, text: text)
        let files = EarthFileStore(root: seed.earth)
        let shelf = ToolShelf(
            access: connections.access, setup: connections.setup, keychain: keychain, http: http, text: text,
            notes: NoteStore(database: database, userID: person.id), todos: TodoStore(database: database, userID: person.id),
            journal: JournalStore(database: database), alarm: TodoAlarmClient(text: text), receipts: receipts,
            learning: LearningStore(database: database), audit: AuditStore(database: database), workshop: WorkshopFactors(),
            personID: person.id, stock: stock, packs: packs, projects: projectList, folders: projectList,
            driveRoot: { [roots] in roots.current()?.id }, draws: drawsTools,
            stockFiles: StockFileStore(root: { [fallback = stash?.first.supportDirectory ?? directory] in
                await MainActor.run { DatasetShelf.active?.first.supportDirectory ?? fallback }
            }),
            files: files, chatFiles: ConversationFileStore(attachments: attachments, files: files, cards: conversationStore), cards: conversationStore,
            steps: conversationStore, skills: skills, memory: memory,
            toolFailed: { [settings] what, error in
                Log.failure("ToolFailed", detail: what + ": " + String(describing: error))
                settings.fail(what + ": " + error.localizedDescription)
            })

        self.folders = folders
        self.projects = projects
        projectTasks = ProjectTasksState(projects: projects) { [shelf, keychain, http] in
            shelf.connector("clickup", .tasks).map { connector in
                ClickUpTaskAdapter(client: ClickUp.ClickUpClient(credentials: ClickUp.CredentialsStore(keychain: keychain, connector: connector.id), http: http))
            }
        }
        projectTime = ProjectTimeState(projects: projects) { [shelf] in shelf.clockodoClient().map(ClockodoTimeAdapter.init) }
        let projectInbox = InboxProjectAdapter(inbox: seed.inbox, calendar: { [shelf] in shelf.calendar() })
        self.projectInbox = projectInbox
        projectMessages = ProjectMessagesState(port: projectInbox)
        let setupFile = Bundle.main.url(forResource: "draws_setup", withExtension: "json")
        let drawingSetup = DrawingSetupStore.load(setupFile)
        let draws = DrawsState(projects: projects, setup: drawingSetup, port: { [folders] in folders.port })
        draws.packs = DrawingSetupStore.packs(setupFile, layers: DrawsLibrary.layers(drawingSetup.words.pack))
        draws.setupProblem = DrawingSetupStore.problem(setupFile)
        draws.linksProjects = { [settings] in settings.drawsProjects }
        draws.templatesFolder = { [settings] in settings.drawsTemplates.isEmpty ? nil : URL(fileURLWithPath: settings.drawsTemplates, isDirectory: true) }
        draws.recentProjectIDs = { [settings] in settings.drawsRecent }
        draws.notedProject = { [settings] id in settings.noteDrawsProject(id) }
        draws.company = { [settings] in settings.company[CompanyEntry.name.rawValue] ?? "" }
        draws.draftFolder = DrawsWorks.folder()
        draws.mastersFallback = DrawsWorks.masters()
        draws.ownFile = DrawsWorks.own()
        draws.load()
        draws.refreshWorks()
        if let place = settings.drawsPlace.flatMap({ try? JSONDecoder().decode(DrawsPlace.self, from: $0) }) { draws.resume(place) }
        if let inks = settings.drawsInks.flatMap({ try? JSONDecoder().decode(CompareInks.self, from: $0) }) { draws.compareInks = inks }
        draws.keepCompareInks = { [settings] inks in
            if let data = try? JSONEncoder().encode(inks) { settings.keepDrawsInks(data) }
        }
        draws.findPictures = { text in
            guard let shelf = DatasetShelf.active else { return [] }
            let found = shelf.datasets.filter { $0.folder != nil }.flatMap { shelf.media(of: $0.id)?.find(text, limit: .max) ?? [] }
            return found.filter { $0.kind == .image }.map { BoardFind(id: $0.id, url: $0.url, name: $0.name, place: $0.folder) }
        }
        let words = draws.setup.words
        let packLibrary = PlanEngine.packLibrary(draws.packs.kitchen)
        draws.library = { [stash, weak draws] in packLibrary + DrawsLibrary.cabinets(DatasetShelf.active ?? stash, words: words) + (draws?.ownCabinets ?? []) }
        self.draws = draws
        let checkout = CheckoutState()
        checkout.register(CheckoutTarget(id: "draws.board", needs: [.picture], label: { [weak draws] in
            let name = draws?.workName ?? ""
            return Texts().format("draws.checkout.board", name.isEmpty ? Texts().string("draws.project.without") : name)
        }) { [weak draws] pieces in
            guard let draws else { return CheckoutResult(taken: 0) }
            let ids = pieces.compactMap { piece in
                piece.picture.map { draws.collect($0, roles: piece.roles, origin: piece.origin, source: piece.reference) }
            }
            return CheckoutResult(taken: ids.count) { [weak draws] in draws?.removeCollected(Set(ids)) }
        })
        checkout.register(ApplianceList.target(projects: projects, draws: draws) { [settings] in settings.company[CompanyEntry.name.rawValue] ?? "" })
        self.checkout = checkout
        let sections = LaneSections(settings.laneSections.flatMap { try? JSONDecoder().decode(LaneSections.Choice.self, from: $0) } ?? LaneSections.Choice())
        sections.changed = { [settings] choice in
            if let data = try? JSONEncoder().encode(choice) { settings.keepLaneSections(data) }
        }
        laneSections = sections
        folders.changed = { [projects, draws] in
            Task { @MainActor in
                await projects.reload()
                draws.followFolders()
            }
        }
        drawsTools.draws = draws
        self.form = form
        self.attachments = attachments
        self.directory = directory
        self.database = database
        self.settingStore = settingStore
        self.settings = settings
        self.keychain = keychain
        catalog = ConnectorCatalogStore.standard
        self.connections = connections
        inbox = seed.inbox
        mailEvents = seed.events
        self.receipts = receipts
        self.conversationStore = conversationStore
        let privacyStore = PrivacyStore(database: database)
        self.privacyStore = privacyStore
        self.shelf = shelf
        let articles = shelf.articles()
        self.articles = articles
        let groups = shelf.groups(articles: articles)
        toolCounts.count(groups)
        DrawsPrice.wire(draws, engine: shelf.priceEngine(articles: articles))
        let conversationEngine = ConversationEngine(
            messages: conversationStore, provider: seed.provider ?? claude, registry: shelf.registry(groups), text: text,
            summaries: SummaryStore(database: database, userID: person.id), log: ConnectorLogStore(database: database),
            skills: skills, memory: memory)
        self.conversationEngine = conversationEngine
        let proposals = ProposalAdapter(projects: projects, inbox: seed.inbox, attachments: attachments, files: files, folders: projectList,
                                        text: text,
                                        time: { [shelf] in shelf.timeBooking() }, offers: { [shelf] in shelf.offerDrafts() },
                                        targets: ProposalTargets(contacts: { [shelf] in shelf.contactSaving() }, events: { [shelf] in shelf.eventSaving() },
                                                                   tasks: { [shelf] in shelf.taskChanges() }))
        usage = UsageState(store: usageStore)
        models = ModelChoiceState(port: seed.models, keys: claudeKeys)
        chat = ChatState(messages: conversationStore, threads: conversationStore, engine: conversationEngine, attachments: attachments,
                         privacy: privacyStore, actor: person.id, stock: stock, packs: packs, proposals: proposals)
        refreshContacts()
    }

    static func quoteTexts() -> QuoteTexts {
        let texts = Texts()
        return QuoteTexts(dated: texts.string("mail.compose.quote.dated"), undated: texts.string("mail.compose.quote.undated"), locale: texts.locale)
    }

    func reshelve() {
        articles = shelf.articles()
        DrawsPrice.wire(draws, engine: shelf.priceEngine(articles: articles))
        let groups = shelf.groups(articles: articles)
        toolCounts.count(groups)
        conversationEngine.update(registry: shelf.registry(groups))
        refreshContacts()
    }

    func clearArticles() async {
        await articles?.reset()
    }

    func refreshContacts() {
        let directory = inbox.directory
        directory.configure(shelf.contactFeeds())
        Task { await directory.refresh() }
    }

    private static func providers(directory: URL, catalog: ConnectorCatalogStore, http: URLSession, models: ServerModels,
                                  roots: DriveRootStore, drive: DriveConfig,
                                  database: SQLiteStore,
                                  openBrowser: @escaping @Sendable (URL) async -> Bool) -> [any ConnectorProviderPort] {
        let checks: [any ConnectionCheckPort] = [
            AirtableCheck(http: http), ClickUpCheck(http: http), SevdeskCheck(http: http),
            ClockodoCheck(http: http), ShippingCheck(http: http), ClaudeCheck(models: models),
        ]
        var providers: [any ConnectorProviderPort] = []
        if let google = google(directory: directory, http: http, roots: roots, drive: drive, openBrowser: openBrowser) { providers.append(google) }
        if let outlook = outlook(directory: directory, http: http, openBrowser: openBrowser) { providers.append(outlook) }
        providers.append(IMAPAccess(database: database))
        return providers + KeyAccess.all(checks: checks, catalog: catalog)
    }

    private static func google(directory: URL, http: URLSession, roots: DriveRootStore, drive: DriveConfig,
                               openBrowser: @escaping @Sendable (URL) async -> Bool) -> GoogleAccess? {
        guard let file = ConnectorCatalogStore.standard.info("google")?.setupFile,
              let config = clientConfig(directory, file, failure: "GoogleConfigUnread") else { return nil }
        return GoogleAccess(
            config: config, drive: drive, http: http, openBrowser: openBrowser,
            acceptedPage: signInPage(title: String(localized: String.LocalizationValue("google.oauth.accepted")), accepted: true),
            unreadablePage: signInPage(title: String(localized: String.LocalizationValue("google.oauth.unreadable")), accepted: false),
            roots: roots)
    }

    private static func outlook(directory: URL, http: URLSession,
                                openBrowser: @escaping @Sendable (URL) async -> Bool) -> OutlookAccess? {
        guard let config = clientConfig(directory, OutlookAccess.clientFileName, failure: "MicrosoftRegistrationUnread") else { return nil }
        return OutlookAccess(
            config: config, http: http, openBrowser: openBrowser,
            acceptedPage: signInPage(title: String(localized: String.LocalizationValue("microsoft.oauth.accepted")), accepted: true),
            unreadablePage: signInPage(title: String(localized: String.LocalizationValue("microsoft.oauth.unreadable")), accepted: false))
    }

    private static func clientConfig(_ directory: URL, _ fileName: String, failure: String) -> ClientConfig? {
        do {
            return try ClientConfigStore(file: directory.appendingPathComponent(fileName)).load()
        } catch {
            Log.failure(failure, detail: String(describing: error))
            return nil
        }
    }

    private nonisolated static var openURL: String {
        let types = Bundle.main.infoDictionary?["CFBundleURLTypes"] as? [[String: Any]]
        guard let scheme = (types?.first?["CFBundleURLSchemes"] as? [String])?.first else { return "" }
        return scheme + "://open"
    }

    private nonisolated static func signInPage(title: String, accepted: Bool) -> String {
        let line = accepted
            ? String(localized: String.LocalizationValue("shell.signin.close"))
            : String(localized: String.LocalizationValue("shell.signin.retry"))
        let texts = SignInPageEngine.Texts(
            language: Bundle.main.preferredLocalizations.first ?? Bundle.main.developmentLocalization ?? "",
            wordmark: AppIdentity.name, title: title, line: line, style: SignInStyle.css, openURL: openURL)
        return accepted ? SignInPageEngine.acceptedPage(texts) : SignInPageEngine.unreadablePage(texts)
    }

    private static func ports() -> PortRegistry {
        var registry = PortRegistry().withMail().withFiles()
        registry.register((any MailSearchPort).self, capability: .mail)
        registry.register((any CalendarPort).self, capability: .calendar)
        registry.register((any GoogleContactsPort).self, capability: .contacts)
        registry.register((any Assistant.DrivePort).self, capability: .files)
        return registry
    }
}
