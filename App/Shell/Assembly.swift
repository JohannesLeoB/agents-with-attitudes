import Airtable
import Assistant
import Chrome
import ClickUp
import Clockodo
import Core
import Design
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
import Shipping
import Stash
import Storage

@MainActor
final class Assembly {
    static let legacyHubFile = "hub.sqlite"
    static let attachmentsFolder = "attachments"
    static let assistantArea = "assistant"
    static let workshopFactorsKey = AppIdentity.estimateStoredName + ".workshopFactors"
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
    let toolUse = ToolUse()
    let stash: DatasetShelf?
    let stashFailed: Bool
    let packAdapter: StashPackAdapter
    let roots: DriveRootStore
    let folders: FolderConnectorState
    let projects: ProjectsState
    let form: ProjectFormState
    let draws: DrawsState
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
        let roots = DriveRootStore(settings: settingStore, configured: DriveConfigStore.load(in: directory).projectsRoot)
        let configuration = Configuration(
            person: Self.localPerson, company: CompanySetup(),
            providers: Self.providers(directory: directory, catalog: catalog, http: http, models: models,
                                      roots: roots,
                                      database: database,
                                      openBrowser: openBrowser),
            keychain: keychain, cadence: TimerCadence(), cost: CostStore(database: database), catalog: Self.ports(),
            cadences: Self.cadences,
            writeFailed: { [settings] in settings.failed() })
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
        let stored = try settingStore.value(Self.workshopFactorsKey, as: [String: Double].self)
        let workshop = WorkshopFactors(stored ?? [:])
        if stored == nil { try settingStore.store(workshop.values, forKey: Self.workshopFactorsKey) }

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
        folders.changed = { [projects] in Task { await projects.reload() } }
        let form = ProjectFormState(store: ProjectFormStore(settings: settingStore, preset: Bundle.main.url(forResource: "project_form", withExtension: "json")))
        let projectList = ProjectListAdapter(state: projects, form: form, text: text)
        let files = EarthFileStore(root: seed.earth)
        let shelf = ToolShelf(
            access: connections.access, setup: connections.setup, keychain: keychain, http: http, text: text,
            notes: NoteStore(database: database, userID: person.id), todos: TodoStore(database: database, userID: person.id),
            journal: JournalStore(database: database), alarm: TodoAlarmClient(text: text), receipts: receipts,
            learning: LearningStore(database: database), audit: AuditStore(database: database), workshop: workshop,
            personID: person.id, stock: stock, packs: packs, projects: projectList, folders: projectList,
            driveRoot: { [roots] in roots.current()?.id }, draws: drawsTools,
            stockFiles: StockFileStore(root: { [fallback = stash?.first.supportDirectory ?? directory] in
                await MainActor.run { DatasetShelf.active?.first.supportDirectory ?? fallback }
            }),
            files: files, chatFiles: ConversationFileStore(attachments: attachments, files: files, cards: conversationStore), cards: conversationStore,
            steps: conversationStore, skills: skills, memory: memory)

        self.folders = folders
        self.projects = projects
        let setupFile = Bundle.main.url(forResource: "draws_setup", withExtension: "json")
        let drawingSetup = DrawingSetupStore.load(setupFile)
        let draws = DrawsState(projects: projects, setup: drawingSetup, port: { [folders] in folders.port })
        draws.packs = DrawingSetupStore.packs(setupFile, layers: DrawsLibrary.layers(drawingSetup.words.pack))
        draws.linksProjects = { [settings] in settings.drawsProjects }
        draws.recentProjectIDs = { [settings] in settings.drawsRecent }
        draws.notedProject = { [settings] id in settings.noteDrawsProject(id) }
        let words = draws.setup.words
        let packLibrary = PlanEngine.packLibrary(draws.packs.kitchen)
        draws.library = { [stash] in packLibrary + DrawsLibrary.cabinets(DatasetShelf.active ?? stash, words: words) }
        self.draws = draws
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
        let groups = shelf.groups()
        toolUse.count(groups)
        let conversationEngine = ConversationEngine(
            messages: conversationStore, provider: seed.provider ?? claude, registry: shelf.registry(groups), text: text,
            summaries: SummaryStore(database: database, userID: person.id), log: ConnectorLogStore(database: database),
            skills: skills, memory: memory)
        self.conversationEngine = conversationEngine
        let proposals = ProposalAdapter(projects: projects, inbox: seed.inbox, attachments: attachments, files: files, folders: projectList,
                                        text: text,
                                        time: { [shelf] in shelf.timeBooking() }, offers: { [shelf] in shelf.offerDrafts() })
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
        let groups = shelf.groups()
        toolUse.count(groups)
        conversationEngine.update(registry: shelf.registry(groups))
        refreshContacts()
    }

    func refreshContacts() {
        let directory = inbox.directory
        directory.configure(shelf.contactFeeds())
        Task { await directory.refresh() }
    }

    private static func providers(directory: URL, catalog: ConnectorCatalogStore, http: URLSession, models: ServerModels,
                                  roots: DriveRootStore,
                                  database: SQLiteStore,
                                  openBrowser: @escaping @Sendable (URL) async -> Bool) -> [any ConnectorProviderPort] {
        let checks: [any ConnectionCheckPort] = [
            AirtableCheck(http: http), ClickUpCheck(http: http), SevdeskCheck(http: http),
            ClockodoCheck(http: http), ShippingCheck(http: http), ClaudeCheck(models: models),
        ]
        var providers: [any ConnectorProviderPort] = []
        if let google = google(directory: directory, http: http, roots: roots, openBrowser: openBrowser) { providers.append(google) }
        if let outlook = outlook(directory: directory, http: http, openBrowser: openBrowser) { providers.append(outlook) }
        providers.append(IMAPAccess(database: database))
        return providers + KeyAccess.all(checks: checks, catalog: catalog)
    }

    private static func google(directory: URL, http: URLSession, roots: DriveRootStore,
                               openBrowser: @escaping @Sendable (URL) async -> Bool) -> GoogleAccess? {
        guard let config = clientConfig(directory, GoogleAccess.clientFileName, failure: "GoogleConfigUnread") else { return nil }
        return GoogleAccess(
            config: config, drive: DriveConfigStore.load(in: directory), http: http, openBrowser: openBrowser,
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

@MainActor
struct ToolShelf {
    let access: any AccessPort
    let setup: any SetupPort
    let keychain: any KeychainPort
    let http: any Core.HttpPort
    let text: any TextPort
    let notes: NoteStore
    let todos: TodoStore
    let journal: JournalStore
    let alarm: any AlarmPort
    let receipts: ReceiptStore
    let learning: LearningStore
    let audit: AuditStore
    let workshop: WorkshopFactors
    let personID: String
    let stock: (any StashStockPort)?
    let packs: (any PackPort)?
    let projects: any ProjectListPort
    let folders: any ProjectFolderPort
    let driveRoot: @Sendable () -> String?
    let draws: (any DrawsPort)?
    let stockFiles: any StockFilePort
    let files: EarthFileStore
    let chatFiles: ConversationFileStore
    let cards: any ConversationCardsPort
    let steps: any StepPort
    let skills: SkillStore
    let memory: MemoryStore

    func groups() -> [ToolGroup] {
        let catalog = connector("airtable", .catalog)
        let articles = airtableClient(catalog).map { ArticleStore(fetch: $0) }
        return [ToolGroup(user: .earth, tools: workbench()), ToolGroup(user: .projectFolder, tools: projectFolder()), ToolGroup(user: nil, tools: local()),
                estimate(catalog, articles: articles)] + google() + clickUp() + clockodo() + sevdesk() + shipping() + airtable(articles: articles)
    }

    func registry(_ groups: [ToolGroup]) -> ToolRegistry {
        ToolRegistry(tools: groups.flatMap(\.tools), waiting: waiting())
    }

    static let waitingTools: [(provider: String, capability: Capability, tools: [String])] = [
        ("google", .mail, ["read_mail", "search_mail"]),
        ("google", .calendar, ["list_events", "propose_event", "suggest_event_link"]),
        ("google", .contacts, ["search_contacts", "propose_contact"]),
        ("google", .files, ["list_drive_folder", "read_drive_file", "find_offers"]),
        ("clickup", .tasks, ["list_clickup_tasks", "propose_clickup_change"]),
        ("clockodo", .time, ["list_time_entries", "propose_time_entry"]),
        ("sevdesk", .documents, ["list_receipts", "propose_offer_draft"]),
        ("dhl", .shipping, ["track_shipment"]),
        ("airtable", .catalog, ["search_catalog"]),
        ("airtable", .stock, ["list_warehouse"]),
    ]

    private func waiting() -> [WaitingTools] {
        let missing = Self.waitingTools.filter { connector($0.provider, $0.capability) == nil }
        var found: [WaitingTools] = []
        for entry in missing {
            let name = text.text(ConnectorCatalogStore.standard.info(forProvider: entry.provider)?.nameKey ?? entry.provider, [])
            if let index = found.firstIndex(where: { $0.connector == name }) {
                found[index] = WaitingTools(connector: name, tools: found[index].tools + entry.tools)
            } else {
                found.append(WaitingTools(connector: name, tools: entry.tools))
            }
        }
        return found
    }

    func connector(_ provider: String, _ capability: Capability? = nil) -> Connector? {
        setup.connectors.first { connector in
            connector.provider == provider && connector.state.isConnected && (capability.map { connector.capabilities.contains($0) } ?? true)
        }
    }

    private func workbench() -> [any ToolPort] {
        [
            ReadFileTool(files: files), WriteFileTool(files: files), EditFileTool(files: files), ListFilesTool(files: files),
            GrepFilesTool(files: files), CreateStepsTool(store: steps), UpdateStepsTool(store: steps), LoadSkillTool(skills: skills),
            RememberFactTool(memory: memory), ForgetFactTool(memory: memory),
        ]
    }

    private func local() -> [any ToolPort] {
        [
            CreateNoteTool(notes: notes), UpdateNoteTool(notes: notes), DeleteNoteTool(notes: notes), ListNotesTool(notes: notes),
            CreateTodoTool(todos: todos, alarm: alarm), CompleteTodoTool(todos: todos, alarm: alarm),
            DeleteTodoTool(todos: todos, alarm: alarm), ListTodosTool(todos: todos),
            LogFrictionPointTool(journal: journal), ListProjectsTool(projects: projects),
            ProposeProjectChangeTool(projects: projects, text: text),
            ProposeShippingLabelTool(), ProposeMailDraftTool(),
        ] + (stock.map { stock in
            [SearchStockTool(stock: stock), ListLowStockTool(stock: stock), ReadStockItemTool(stock: stock), ListStockLinksTool(stock: stock),
             CompareStockItemsTool(stock: stock), ListReorderTool(stock: stock, files: stockFiles, text: text), ListStockProjectsTool(stock: stock),
             ReadStockNeedsTool(stock: stock, files: stockFiles, text: text),
             ProposeStockProjectTool(stock: stock, files: stockFiles, text: text),
             ShowStockItemsTool(stock: stock), ProposeStockChangeTool(stock: stock, text: text), VerifyCompatibilityTool(stock: stock),
             ProposeCartItemTool(projects: projects, stock: stock)]
        } ?? []) + (packs.map { [CreatePackHandoutTool(packs: $0)] } ?? [])
            + (draws.map { [ReadConfiguratorTool(draws: $0), ChangeConfiguratorTool(draws: $0), ReadPlanTool(draws: $0), ChangePlanTool(draws: $0)] } ?? [])
    }

    private func projectFolder() -> [any ToolPort] {
        [SaveToProjectFolderTool(projects: projects, folders: folders, files: chatFiles),
         FillFormTool(files: chatFiles, projects: projects, folders: folders, text: text)]
    }

    private func estimate(_ airtable: Connector?, articles: ArticleStore?) -> ToolGroup {
        ToolGroup(user: airtable == nil ? nil : .connector("airtable", .catalog),
                  tools: [EstimateProjectTool(estimates: estimateEngine(airtable, articles: articles))])
    }

    private func google() -> [ToolGroup] {
        var groups: [ToolGroup] = []
        if let mail = connector("google", .mail), let port = try? access.port((any MailSearchPort).self, for: mail.id) {
            groups.append(ToolGroup(user: .connector("google", .mail), tools: [ReadMailTool(mail: port), SearchMailTool(mail: port)]))
        }
        if let calendar = connector("google", .calendar), let port = try? access.port((any CalendarPort).self, for: calendar.id) {
            groups.append(ToolGroup(user: .connector("google", .calendar),
                                    tools: [ListEventsTool(calendar: port), ProposeEventTool(), SuggestEventLinkTool()]))
        }
        if let contacts = connector("google", .contacts), let port = try? access.port((any GoogleContactsPort).self, for: contacts.id) {
            groups.append(ToolGroup(user: .connector("google", .contacts),
                                    tools: [SearchContactsTool(contacts: port), ProposeContactTool()]))
        }
        if let files = connector("google", .files), let port = try? access.port((any Assistant.DrivePort).self, for: files.id) {
            groups.append(ToolGroup(user: .connector("google", .files),
                                    tools: [ListDriveFolderTool(drive: port, root: driveRoot), ReadDriveFileTool(drive: port, root: driveRoot),
                                            FindOffersTool(drive: port, root: driveRoot)]))
        }
        return groups
    }

    private func clickUp() -> [ToolGroup] {
        guard let connector = connector("clickup", .tasks) else { return [] }
        let client = ClickUp.ClickUpClient(credentials: ClickUp.CredentialsStore(keychain: keychain, connector: connector.id), http: http)
        let board = TaskBoardClient(read: client, write: client)
        return [ToolGroup(user: .connector("clickup", .tasks), tools: [ListClickUpTasksTool(board: board, lists: []), ProposeClickUpChangeTool(board: board, lists: [])])]
    }

    private func clockodo() -> [ToolGroup] {
        guard let connector = connector("clockodo", .time) else { return [] }
        let client = ClockodoClient(credentials: Clockodo.CredentialsStore(keychain: keychain, connector: connector.id), http: http)
        return [ToolGroup(user: .connector("clockodo", .time), tools: [ListTimeEntriesTool(time: client), ProposeTimeEntryTool(time: client, text: text)])]
    }

    func timeBooking() -> (any TimeBookingPort)? {
        connector("clockodo", .time).map { ClockodoClient(credentials: Clockodo.CredentialsStore(keychain: keychain, connector: $0.id), http: http) }
    }

    private func sevdesk() -> [ToolGroup] {
        connector("sevdesk", .documents) == nil ? []
            : [ToolGroup(user: .connector("sevdesk", .documents), tools: [ListReceiptsTool(receipts: receipts), ProposeOfferDraftTool(cards: cards, text: text)])]
    }

    func offerDrafts() -> (any OfferDraftPort)? {
        connector("sevdesk", .documents).map { OfferDraftClient(credentials: Sevdesk.CredentialsStore(keychain: keychain, connector: $0.id), http: http, text: text) }
    }

    private func shipping() -> [ToolGroup] {
        guard let connector = connector("dhl", .shipping) else { return [] }
        let key: String?
        do {
            key = try keychain.get(KeySlot(connector: connector.id, name: "key"))
        } catch {
            Log.failure("ShippingKeyUnread", detail: String(describing: error))
            return []
        }
        return [ToolGroup(user: .connector("dhl", .shipping),
                          tools: [TrackShipmentTool(shipments: ShipmentClient(tracking: TrackingClient(apiKey: key, http: http), text: text))])]
    }

    func airtableClient(_ connector: Connector?) -> Airtable.AirtableClient? {
        connector.map { Airtable.AirtableClient(credentials: Airtable.CredentialsStore(keychain: keychain, connector: $0.id), http: http) }
    }

    func datasetPorts() -> [any DatasetConnectorPort] {
        setup.connectors.filter { $0.provider == AirtableDatasetAdapter.kind && $0.state.isConnected }
            .map { AirtableDatasetAdapter(connector: $0, keychain: keychain, http: http) }
    }

    private func airtable(articles: ArticleStore?) -> [ToolGroup] {
        let catalog = articles.map {
            ToolGroup(user: .connector("airtable", .catalog), tools: [SearchCatalogTool(catalog: $0)])
        }
        let stock = airtableClient(connector("airtable", .stock)).map {
            ToolGroup(user: .connector("airtable", .stock), tools: [ListWarehouseTool(stock: StockStore(fetch: $0))])
        }
        return [catalog, stock].compactMap { $0 }
    }

    private func estimateEngine(_ airtable: Connector?, articles: ArticleStore?) -> EstimateEngine {
        let client = airtableClient(airtable)
        let learned = LearnedAnchorStore(store: learning)
        let pdf = PdfAnchorStore(store: learning)
        var primary: any PriceAnchorPort = SeedAnchors()
        if let client {
            let anchors = AnchorStore(source: AnchorRowStore(fetch: client), fallback: SeedAnchors())
            Task {
                do { _ = try await anchors.warmUp() } catch { Log.failure("AnchorsUnwarmed", detail: String(describing: error)) }
            }
            primary = anchors
        }
        return learning.estimateEngine(
            anchors: CompositeAnchorStore(primary: primary, learned: learned, pdfLearned: pdf),
            articlePrices: articles,
            auditStore: audit,
            parameterPort: client.map { EstimateParameterStore(fetch: $0) },
            workshopFactors: workshop,
            actorUserID: personID)
    }
}

extension ToolShelf {
    func contactFeeds() -> [ContactFeed] {
        var feeds: [ContactFeed] = []
        for connector in setup.connectors where connector.provider == "google" && connector.state.isConnected && connector.capabilities.contains(.contacts) {
            let port: any GoogleContactsPort
            do {
                port = try access.port((any GoogleContactsPort).self, for: connector.id)
            } catch {
                Log.failure("ContactFeedUnmade", detail: String(describing: error))
                continue
            }
            guard let feed = port as? any ContactFeedPort else { continue }
            feeds.append(ContactFeed(source: .google(connector), port: feed))
        }
        if let client = airtableClient(connector("airtable", .customers)) {
            let customers = CustomerContactStore(fetch: client)
            if customers.configured { feeds.append(ContactFeed(source: .airtable, port: customers)) }
        }
        return feeds
    }
}

enum ToolUser: Hashable {
    case connector(String, Capability)
    case projectFolder
    case earth
}

struct ToolGroup {
    let user: ToolUser?
    let tools: [any ToolPort]
}
