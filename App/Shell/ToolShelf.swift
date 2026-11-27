import Airtable
import Assistant
import ClickUp
import Clockodo
import Core
import Estimate
import Foundation
import Hub
import Observation
import Sevdesk
import Shipping
import Stash
import Storage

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
    let toolFailed: @MainActor (String, any Error) -> Void

    func articles() -> ArticleStore? {
        airtableClient(connector("airtable", .catalog)).map { ArticleStore(fetch: $0) }
    }

    func groups(articles: ArticleStore?) -> [ToolGroup] {
        let catalog = connector("airtable", .catalog)
        return [ToolGroup(user: .earth, tools: workbench()), ToolGroup(user: .projectFolder, tools: projectFolder()), ToolGroup(user: nil, tools: local()),
                estimate(catalog, articles: articles)] + google() + clickUp() + clockodo() + sevdesk() + shipping() + airtable(articles: articles)
    }

    func registry(_ groups: [ToolGroup]) -> ToolRegistry {
        ToolRegistry(tools: groups.flatMap(\.tools), waiting: waiting())
    }

    static let waitingTools: [(provider: String, capability: Capability, tools: [String])] = [
        ("google", .mail, [ReadMailTool.toolName, SearchMailTool.toolName]),
        ("google", .calendar, [ListEventsTool.toolName, ProposeEventTool.toolName, SuggestEventLinkTool.toolName]),
        ("google", .contacts, [SearchContactsTool.toolName, ProposeContactTool.toolName]),
        ("google", .files, [ListDriveFolderTool.toolName, ReadDriveFileTool.toolName, FindOffersTool.toolName]),
        ("clickup", .tasks, [ListClickUpTasksTool.toolName, ProposeClickUpChangeTool.toolName]),
        ("clockodo", .time, [ListTimeEntriesTool.toolName, ProposeTimeEntryTool.toolName]),
        ("sevdesk", .documents, [ListReceiptsTool.toolName, ProposeOfferDraftTool.toolName]),
        ("dhl", .shipping, [TrackShipmentTool.toolName]),
        ("airtable", .catalog, [SearchCatalogTool.toolName]),
        ("airtable", .stock, [ListWarehouseTool.toolName]),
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
             SaveStockProjectFileTool(stock: stock, files: stockFiles, text: text),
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
        if let port = googlePort((any MailSearchPort).self, .mail) {
            groups.append(ToolGroup(user: .connector("google", .mail), tools: [ReadMailTool(mail: port), SearchMailTool(mail: port)]))
        }
        if let port = googlePort((any CalendarPort).self, .calendar) {
            groups.append(ToolGroup(user: .connector("google", .calendar),
                                    tools: [ListEventsTool(calendar: port), ProposeEventTool(), SuggestEventLinkTool()]))
        }
        if let port = googlePort((any GoogleContactsPort).self, .contacts) {
            groups.append(ToolGroup(user: .connector("google", .contacts),
                                    tools: [SearchContactsTool(contacts: port), ProposeContactTool()]))
        }
        if let port = googlePort((any Assistant.DrivePort).self, .files) {
            groups.append(ToolGroup(user: .connector("google", .files),
                                    tools: [ListDriveFolderTool(drive: port, root: driveRoot), ReadDriveFileTool(drive: port, root: driveRoot),
                                            FindOffersTool(drive: port, root: driveRoot)]))
        }
        return groups
    }

    private func googlePort<P>(_ type: P.Type, _ capability: Capability) -> P? {
        guard let found = connector("google", capability) else { return nil }
        do {
            return try access.port(type, for: found.id)
        } catch {
            toolFailed("google." + capability.rawValue, error)
            return nil
        }
    }

    private func clickUp() -> [ToolGroup] {
        guard let connector = connector("clickup", .tasks) else { return [] }
        let client = ClickUp.ClickUpClient(credentials: ClickUp.CredentialsStore(keychain: keychain, connector: connector.id), http: http)
        let board = TaskBoardClient(read: client, write: client)
        return [ToolGroup(user: .connector("clickup", .tasks), tools: [ListClickUpTasksTool(board: board, projects: projects), ProposeClickUpChangeTool(board: board, projects: projects)])]
    }

    private func clockodo() -> [ToolGroup] {
        guard let connector = connector("clockodo", .time) else { return [] }
        let client = ClockodoClient(credentials: Clockodo.CredentialsStore(keychain: keychain, connector: connector.id), http: http)
        return [ToolGroup(user: .connector("clockodo", .time), tools: [ListTimeEntriesTool(time: client), ProposeTimeEntryTool(time: client, text: text)])]
    }

    func timeBooking() -> (any TimeBookingPort)? {
        clockodoClient()
    }

    func clockodoClient() -> ClockodoClient? {
        connector("clockodo", .time).map { ClockodoClient(credentials: Clockodo.CredentialsStore(keychain: keychain, connector: $0.id), http: http) }
    }

    func contactSaving() -> (any ContactSavePort)? {
        googlePort((any ContactSavePort).self, .contacts)
    }

    func eventSaving() -> (any EventSavePort)? {
        googlePort((any EventSavePort).self, .calendar)
    }

    func taskChanges() -> (any TaskChangePort)? {
        guard let connector = connector("clickup", .tasks) else { return nil }
        let client = ClickUp.ClickUpClient(credentials: ClickUp.CredentialsStore(keychain: keychain, connector: connector.id), http: http)
        return TaskBoardClient(read: client, write: client)
    }

    func calendar() -> (any CalendarPort)? {
        googlePort((any CalendarPort).self, .calendar)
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
        let key = (try? keychain.get(KeySlot(connector: connector.id, name: "key"))) ?? nil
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

    func priceEngine(articles: ArticleStore?) -> EstimateEngine {
        estimateEngine(connector("airtable", .catalog), articles: articles)
    }

    private func estimateEngine(_ airtable: Connector?, articles: ArticleStore?) -> EstimateEngine {
        let client = airtableClient(airtable)
        let learned = LearnedAnchorStore(store: learning)
        let pdf = PdfAnchorStore(store: learning)
        var primary: any PriceAnchorPort = SeedAnchors(Self.estimatePack)
        if let client, !AnchorRowStore.companyTable.isEmpty {
            let anchors = AnchorStore(source: AnchorRowStore(fetch: client), fallback: SeedAnchors(Self.estimatePack), pack: Self.estimatePack)
            Task {
                do { _ = try await anchors.warmUp() } catch { toolFailed("airtable.priceAnchors", error) }
            }
            primary = anchors
        }
        return learning.estimateEngine(
            anchors: CompositeAnchorStore(primary: primary, learned: learned, pdfLearned: pdf),
            articlePrices: articles,
            auditStore: audit,
            parameterPort: EstimateParameterStore.companyTable.isEmpty ? nil : client.map { EstimateParameterStore(fetch: $0) },
            workshopFactors: workshop,
            actorUserID: personID,
            pack: Self.estimatePack)
    }

    static let estimatePack = EstimatePack.load(Bundle.main.url(forResource: "estimate_pack", withExtension: "json"))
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
