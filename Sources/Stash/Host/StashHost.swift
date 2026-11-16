import AppKit
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

@MainActor
public final class StashHost {
    public let container: ModelContainer
    public let dataset: StashDataset
    public let root: URL
    let app = AppState()

    public convenience init() throws {
        try self.init(dataset: .first)
    }

    public convenience init(dataset: StashDataset) throws {
        try self.init(dataset: dataset, root: AppPaths.supportDir)
    }

    public init(dataset: StashDataset, root: URL) throws {
        self.dataset = dataset
        self.root = root
        app.datasetName = dataset.name
        app.datasetID = dataset.id
        app.folder = root
        app.proposals = root.standardizedFileURL == StashSpace.diy.root.standardizedFileURL
        let storeURL = root.appendingPathComponent(dataset.store)
        StashSettings.migrate()
        DiagnosticsRelay.shared.attach(DiagnosticsStore(url: StashSpace.diagnostics(in: root)))
        let schema = Schema([Item.self, Relation.self, StockEntry.self, Attachment.self, BomLine.self,
                              Basket.self, BasketLine.self, Checkout.self, CheckoutLine.self,
                         Project.self, ProjectLine.self])
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        let rescued = EntityRescueStore.read(storeURL: storeURL)
        container = try ModelContainer(for: schema, configurations: [configuration])
        EntityRescueStore.restore(rescued, into: container.mainContext)
        if dataset.id == StashDataset.first.id { InventoryStore.seedIfNeeded(container.mainContext) }
    }

    public var context: ModelContext { container.mainContext }

    public func leading() -> AnyView { AnyView(StashLeading().environment(app).modelContainer(container)) }

    public func center() -> AnyView { AnyView(StashCenter().environment(app).modelContainer(container)) }

    public func trailing() -> AnyView { AnyView(StashTrailing().environment(app).modelContainer(container)) }

    public func floating() -> AnyView { AnyView(FloatingTileView().environment(app).modelContainer(container)) }

    public var title: String { dataset.name }

    func rename(_ name: String) { app.datasetName = name }

    func reportSource(_ result: SourceResult) {
        var parts = ["\(result.entries) Einträge"]
        if result.images > 0 { parts.append("\(result.images) Bilder") }
        if result.relations > 0 { parts.append("\(result.relations) Beziehungen") }
        if !result.extras.isEmpty { parts.append("\(result.extras.count) weitere Felder") }
        app.notify("Eingelesen: " + parts.joined(separator: ", "))
    }

    func failSave(_ error: Error) {
        let title = "Speichern fehlgeschlagen"
        app.failure = title
        app.fail(error, title: title)
    }

    public func addItem() {
        let items = (try? context.fetch(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.position)]))) ?? []
        var filter = SidebarFilter.all
        if case .items(let current) = app.workspace { filter = current }
        ItemActions.add(items: items, filter: filter, context: context, app: app)
    }

    public var supportDirectory: URL { root }

    public var proposalsDirectory: URL { AppPaths.proposalsDir }

    public var sources: [any StashSource] {
        get { app.sources }
        set { app.sources = newValue }
    }

    public var recognizer: ItemRecognizer? {
        get { app.recognizer }
        set { app.recognizer = newValue }
    }
}

struct StashLeading: View {
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var app
    @Query(sort: \Item.position) private var items: [Item]
    @Query private var relations: [Relation]
    @Query(sort: \Basket.created) private var baskets: [Basket]
    @Query private var basketLines: [BasketLine]
    @Query private var checkouts: [Checkout]
    @Query(sort: \Project.created) private var projects: [Project]
    @Query private var projectLines: [ProjectLine]
    @State private var pending: PendingImport?
    @State private var scanning = false
    @State private var syncing = false
    @State private var sourcePending: PendingSource?

    private struct PendingImport: Identifiable {
        let id = UUID()
        let urls: [URL]
        let summary: InventoryStore.ImportSummary
    }

    private struct PendingSource: Identifiable {
        let id = UUID()
        let title: String
        let rows: [[String: String]]
        let diff: SourceDiff
    }

    private var currentFilter: SidebarFilter {
        if case .items(let filter) = app.workspace { return filter }
        return .all
    }

    var body: some View {
        VStack(spacing: 0) {
            SidebarView(items: items, baskets: baskets, basketLines: basketLines, checkoutCount: checkouts.count, projects: projects,
                        projectLines: projectLines, folded: false)
            Tok.C.line.frame(height: Tok.Size.hairline)
            HStack(spacing: 2) {
                AlfaIconButton(symbol: "plus", help: "Neuer Artikel") {
                    ItemActions.add(items: items, filter: currentFilter, context: context, app: app)
                }
                AlfaIconButton(symbol: "barcode.viewfinder", help: "Scannen …") { scanning = true }
                ForEach(Array(app.sources.enumerated()), id: \.offset) { _, source in
                    AlfaIconButton(symbol: "arrow.triangle.2.circlepath", help: syncing ? "Gleiche ab …" : "Abgleich mit \(source.title) …") {
                        if !syncing { runSync(source) }
                    }
                    .opacity(syncing ? 0.4 : 1)
                }
                AlfaIconButton(symbol: "square.and.arrow.down", help: "Importieren …") { runImport() }
                if app.proposals && hasProposals {
                    AlfaIconButton(symbol: "tray.and.arrow.down", help: "Berater-Vorschläge …") { runImport(directory: AppPaths.proposalsDir) }
                }
                AlfaIconButton(symbol: "square.and.arrow.up", help: "Exportieren …") { runExport() }
                AlfaIconButton(symbol: "folder", help: "Datenordner im Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([app.folder ?? AppPaths.supportDir])
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Tok.Space.step8)
            .padding(.vertical, Tok.Space.step4)
        }
        .onChange(of: SignalEngine.review(items), initial: true) { _, count in app.review = count }
        .sheet(isPresented: $scanning) {
            ScanSheet(items: items) { scanning = false }
                .environment(app)
        }
        .confirmationDialog("Abgleich prüfen", isPresented: Binding(get: { sourcePending != nil }, set: { if !$0 { sourcePending = nil } }),
                            presenting: sourcePending) { shown in
            if !shown.diff.isEmpty { Button("Übernehmen") { applySync(shown) } }
        } message: { shown in
            Text(shown.diff.text + (shown.diff.isEmpty ? "" : "\nWerte aus der Quelle ersetzen die lokalen Angaben der gelieferten Spalten."))
        }
        .confirmationDialog("Import prüfen", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
                            presenting: pending) { shown in
            Button("Importieren") { applyImport(shown) }
        } message: { shown in
            Text(shown.summary.text)
        }
    }

    private var hasProposals: Bool {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: AppPaths.proposalsDir.path)) ?? []
        return files.contains { $0.lowercased().hasSuffix(".csv") }
    }

    private func runImport(directory: URL? = nil) {
        let panel = NSOpenPanel()
        if let directory { panel.directoryURL = directory }
        panel.title = "Daten importieren"
        panel.allowedContentTypes = [.commaSeparatedText, .json, .plainText, .png, .jpeg, .zip]
        panel.message = directory == nil ? "CSV, JSON, Bilder oder ZIP wählen" : "Vorschläge des Beraters"
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        do {
            let keys = Set(relations.map { "\($0.positionA)|\($0.kindRaw)|\($0.positionB)" })
            let summary = try InventoryStore.preview(panel.urls, existingPositions: Set(items.map(\.position)), existingRelations: keys)
            pending = PendingImport(urls: panel.urls, summary: summary)
        } catch {
            app.fail(error, title: "Import fehlgeschlagen")
        }
    }

    private func runSync(_ source: any StashSource) {
        app.trace("source.fetch")
        syncing = true
        Task {
            do {
                let rows = try await source.rows()
                sourcePending = PendingSource(title: source.title, rows: rows, diff: SourceRows.diff(rows, items: items))
            } catch {
                app.fail(error, title: "Abgleich nicht möglich")
            }
            syncing = false
        }
    }

    private func applySync(_ shown: PendingSource) {
        app.trace("source.apply")
        do {
            let summary = try InventoryStore.importRows(shown.rows, into: context)
            app.alert = AlertMessage(title: "Abgleich abgeschlossen", text: summary.text)
        } catch {
            app.fail(error, title: "Abgleich fehlgeschlagen")
        }
    }

    private func applyImport(_ shown: PendingImport) {
        app.trace("import.apply")
        do {
            let summary = try InventoryStore.importFiles(shown.urls, into: context)
            app.alert = AlertMessage(title: "Import abgeschlossen", text: summary.text)
        } catch {
            app.fail(error, title: "Import fehlgeschlagen")
        }
    }

    private func runExport() {
        app.trace("export.run")
        let panel = NSOpenPanel()
        panel.title = "Daten exportieren"
        panel.prompt = "Hier exportieren"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        do {
            let images = try InventoryStore.export(to: folder, items: items, relations: relations, projects: projects, projectLines: projectLines, includeImages: true)
            app.alert = AlertMessage(title: "Export abgeschlossen",
                                     text: "\(items.count) Artikel, \(relations.count) Beziehungen und \(images) Bilder wurden nach „\(folder.lastPathComponent)“ geschrieben.")
        } catch {
            app.fail(error, title: "Export fehlgeschlagen")
        }
    }
}

struct StashActionRow: View {
    let symbol: String
    let title: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: Tok.Space.step8) {
                Image(systemName: symbol).font(.system(size: 12)).foregroundStyle(Tok.C.ink3).frame(width: 18)
                Text(title).font(.alfaBody).foregroundStyle(Tok.C.ink).lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Tok.Space.step12)
            .frame(height: 28)
            .contentShape(Rectangle())
            .invertedRow(selected: false, hovering: hovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

struct StashCenter: View {
    @Environment(AppState.self) private var app
    @Query(sort: \Item.position) private var items: [Item]
    @Query private var relations: [Relation]
    @Query(sort: \Basket.created) private var baskets: [Basket]
    @Query private var basketLines: [BasketLine]
    @Query private var checkouts: [Checkout]
    @Query private var checkoutLines: [CheckoutLine]
    @Query(sort: \Project.created) private var projects: [Project]
    @Query private var projectLines: [ProjectLine]
    @Query private var bom: [BomLine]

    var body: some View {
        Group {
            switch app.workspace {
            case .reorder:
                ReorderView(items: items, projects: projects, projectLines: projectLines)
            case .project(let uid):
                if let project = projects.first(where: { $0.uid == uid }) {
                    ProjectView(project: project, items: items, allLines: projectLines, bom: bom)
                } else {
                    Color.clear
                }
            case .items(let filter):
                MiddleLane(allItems: items, filter: filter, relations: relations)
            case .basket(let uid):
                if let basket = baskets.first(where: { $0.uid == uid }) {
                    BasketView(basket: basket, lines: basketLines, items: items, checkouts: checkouts)
                } else {
                    Color.clear
                }
            case .receipts:
                CheckoutsView(checkouts: checkouts, lines: checkoutLines)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .modifier(StashMessages())
    }
}

struct StashMessages: ViewModifier {
    @Environment(AppState.self) private var app

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let text = app.toast {
                    ToastView(text: text, undo: app.toastUndo.map { _ in { app.undoLast() } }).padding(.bottom, Tok.Space.step16)
                }
            }
            .animation(.alfaHover, value: app.toast)
            .alert(app.alert?.title ?? "", isPresented: Binding(get: { app.alert != nil }, set: { if !$0 { app.alert = nil } }),
                   presenting: app.alert) { _ in
                Button("OK") {}
            } message: { shown in
                Text(shown.text)
            }
    }
}

struct StashTrailing: View {
    @Environment(AppState.self) private var app
    @Query(sort: \Item.position) private var items: [Item]
    @Query private var relations: [Relation]
    @Query(sort: \Basket.created) private var baskets: [Basket]
    @Query private var checkouts: [Checkout]
    @Query private var checkoutLines: [CheckoutLine]

    private var selectedItem: Item? { items.first { $0.position == app.selectedPosition } }

    var body: some View {
        Group {
            switch app.workspace {
            case .receipts:
                if let checkout = checkouts.first(where: { $0.uid == app.selectedCheckoutUID }) {
                    ReceiptDetailView(checkout: checkout, lines: checkoutLines, items: items)
                } else {
                    overview
                }
            default:
                if let item = selectedItem {
                    ItemDetailView(item: item, allItems: items, relations: relations).id(item.position)
                } else {
                    overview
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var overview: some View {
        OverviewView(items: items, relationCount: relations.count, basketCount: baskets.count, checkoutCount: checkouts.count)
    }
}

public struct StashSnapshot: Sendable {
    public let position: Int
    public let name: String
    public let quantity: Int
    public let unit: String
    public let minimum: Int
    public let container: String
    public let category: String
}

extension StashHost {
    public func snapshots(matching query: String, limit: Int) -> [StashSnapshot] {
        let tokens = SearchEngine.splitTokens(query)
        let items = (try? context.fetch(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.position)]))) ?? []
        return items.filter { SearchEngine.matches($0, tokens: tokens) }.prefix(limit).map(Self.snapshot)
    }

    public func snapshotsBelowMinimum(limit: Int) -> [StashSnapshot] {
        let items = (try? context.fetch(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.position)]))) ?? []
        return items.filter(\.isBelowMinimum).prefix(limit).map(Self.snapshot)
    }

    private static func snapshot(_ item: Item) -> StashSnapshot {
        StashSnapshot(position: item.position, name: item.name, quantity: item.quantity, unit: item.unit,
                      minimum: item.minQuantity, container: item.container, category: item.mainCategory)
    }
}

public enum StashChange: Sendable, Equatable {
    case book(position: Int, delta: Int)
    case setStock(position: Int, to: Int)
    case basket(position: Int, quantity: Int, name: String)
    case project(position: Int, quantity: Int, name: String)
    case create(fields: [String: String], quantity: Int?)
    case update(position: Int, fields: [String: String])
    case status(position: Int, to: String)
    case delete(position: Int)
}

extension StashHost {
    public func perform(_ change: StashChange) -> Result<String, StashChangeFailure> {
        do {
            let text = try apply(change)
            app.notify("Assistent: \(text)")
            return .success(text)
        } catch {
            return .failure(StashChangeFailure(text: error.localizedDescription))
        }
    }

    private func item(_ position: Int) throws -> Item {
        let found = (try? context.fetch(FetchDescriptor<Item>(predicate: #Predicate { $0.position == position }))) ?? []
        guard let item = found.first else { throw StashError.invalid("Pos \(position) gibt es nicht.") }
        return item
    }

    private func apply(_ change: StashChange) throws -> String {
        switch change {
        case .book(let position, let delta):
            let item = try item(position)
            try StockEngine.adjust(item, by: delta, text: "Assistent", context: context)
            return "Pos \(position) \(delta > 0 ? "+" : "")\(delta) \(item.unit), jetzt \(item.quantity)"
        case .setStock(let position, let target):
            let item = try item(position)
            try StockEngine.set(item, to: target, text: "Assistent", context: context)
            return "Pos \(position) auf \(item.quantity) \(item.unit) gesetzt"
        case .basket(let position, let quantity, let name):
            let item = try item(position)
            let title = name.isEmpty ? "Assistent" : name
            let baskets = (try? context.fetch(FetchDescriptor<Basket>())) ?? []
            let basket = baskets.first { $0.name.localizedCaseInsensitiveCompare(title) == .orderedSame } ?? {
                let fresh = Basket(name: title)
                context.insert(fresh)
                return fresh
            }()
            BasketActions.add(item, to: basket, qty: max(1, quantity), context: context)
            return "Pos \(position) \(max(1, quantity))\u{00D7} in Korb \(basket.name)"
        case .project(let position, let quantity, let name):
            _ = try item(position)
            let projects = (try? context.fetch(FetchDescriptor<Project>())) ?? []
            let wanted = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let project = projects.first { $0.name.localizedCaseInsensitiveCompare(wanted) == .orderedSame || $0.number == wanted } ?? {
                let fresh = Project(name: wanted)
                context.insert(fresh)
                return fresh
            }()
            let lines = (try? context.fetch(FetchDescriptor<ProjectLine>())) ?? []
            try ProjectEngine.addItem(to: project, position: position, qty: max(1, quantity), lines: lines, context: context)
            try context.save()
            return "Pos \(position) \(max(1, quantity))\u{00D7} ins Projekt \(project.name)"
        case .create(let fields, let quantity):
            let items = (try? context.fetch(FetchDescriptor<Item>())) ?? []
            let item = Item(position: (items.map(\.position).max() ?? 0) + 1)
            item.status = .active
            item.container = items.last?.container ?? ""
            try StashFieldEngine.write(fields, to: item)
            item.quantity = max(0, quantity ?? 0)
            context.insert(item)
            try context.save()
            app.select(item.position)
            return "Pos \(item.position) \(item.name) angelegt"
        case .update(let position, let fields):
            let item = try item(position)
            try StashFieldEngine.write(fields, to: item)
            try context.save()
            return "Pos \(position) geändert: " + fields.keys.sorted().joined(separator: ", ")
        case .status(let position, let raw):
            let item = try item(position)
            guard let status = ItemStatus.allCases.first(where: {
                $0.rawValue == raw.lowercased() || $0.title.lowercased() == raw.lowercased()
            }) else { throw StashError.invalid("Status \(raw) gibt es nicht.") }
            item.status = status
            try context.save()
            return "Pos \(position): \(status.title)"
        case .delete(let position):
            let item = try item(position)
            let name = item.name
            if !item.status.allowsDelete { item.status = .archived }
            ItemActions.delete(item, context: context, app: app)
            return "Pos \(position) \(name) gelöscht"
        }
    }
}

public struct StashChangeFailure: Error, Sendable, Equatable {
    public let text: String
}

extension StashHost {
    public func show(positions: [Int]) -> Int {
        let known = Set(((try? context.fetch(FetchDescriptor<Item>())) ?? []).map(\.position))
        let found = positions.filter(known.contains)
        app.show(picked: found)
        return found.count
    }

    public func clearPicked() {
        app.picked = []
    }
}

extension StashHost {
    public func itemDetail(position: Int) -> StashItemDetail? {
        let items = (try? context.fetch(FetchDescriptor<Item>(predicate: #Predicate { $0.position == position }))) ?? []
        return StashQuery.detail(position: position, items: items)
    }

    public func links(of position: Int, kind: String?, limit: Int) -> [StashLinkLine] {
        let items = (try? context.fetch(FetchDescriptor<Item>())) ?? []
        let relations = (try? context.fetch(FetchDescriptor<Relation>())) ?? []
        return StashQuery.links(position: position, kind: kind, items: items, relations: relations, limit: limit)
    }
}

public struct StashReorderLine: Sendable, Equatable {
    public let position: Int
    public let name: String
    public let unit: String
    public let quantity: Int
    public let minimum: Int
    public let target: Int
    public let suggested: Int
    public let projectShortage: Int
    public let reason: String
    public let link: String
}

public struct StashProjectSummary: Sendable, Equatable {
    public let name: String
    public let number: String
    public let status: String
    public let lines: Int
    public let shortages: Int
}

public struct StashProjectEntry: Sendable, Equatable {
    public let position: Int
    public let name: String
    public let unit: String
    public let assembly: Int
    public let state: String
    public let needed: Int
    public let free: Int
    public let shortage: Int
}

public enum StashPlan: Sendable, Equatable {
    case notFound
    case ambiguous([String])
    case found(title: String, status: String, entries: [StashProjectEntry], file: String)
}

extension StashHost {
    private func fetchAll() -> (items: [Item], projects: [Project], lines: [ProjectLine]) {
        ((try? context.fetch(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.position)]))) ?? [],
         (try? context.fetch(FetchDescriptor<Project>(sortBy: [SortDescriptor(\.created)]))) ?? [],
         (try? context.fetch(FetchDescriptor<ProjectLine>())) ?? [])
    }

    public func reorder(limit: Int) -> [StashReorderLine] {
        let data = fetchAll()
        let shortages = ProjectEngine.shortages(items: data.items, projects: data.projects, lines: data.lines)
        return ReorderEngine.lines(items: data.items, projectShortages: shortages).prefix(limit).map { line in
            StashReorderLine(position: line.position, name: line.name, unit: line.unit, quantity: line.quantity, minimum: line.minimum,
                             target: line.target, suggested: line.suggested, projectShortage: line.projectShortage,
                             reason: ReorderEngine.reasonText(line.reason), link: line.link)
        }
    }

    public func reorderFile() -> String {
        let data = fetchAll()
        let shortages = ProjectEngine.shortages(items: data.items, projects: data.projects, lines: data.lines)
        return ReorderEngine.fileContent(ReorderEngine.lines(items: data.items, projectShortages: shortages))
    }

    public func projectSummaries() -> [StashProjectSummary] {
        let data = fetchAll()
        return data.projects.map { project in
            let entries = ProjectEngine.availability(of: project, items: data.items, lines: data.lines)
            return StashProjectSummary(name: project.name, number: project.number, status: project.status.title, lines: entries.count,
                                       shortages: entries.filter { $0.shortage > 0 }.count)
        }
    }

    public func plan(project query: String) -> StashPlan {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        guard !needle.isEmpty else { return .notFound }
        let data = fetchAll()
        func fold(_ text: String) -> String { text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current) }
        let exact = data.projects.filter { fold($0.name) == needle || fold($0.number) == needle }
        let hits = exact.isEmpty ? data.projects.filter { fold($0.title).contains(needle) } : exact
        guard let project = hits.first else { return .notFound }
        if hits.count > 1 { return .ambiguous(hits.map(\.title)) }
        let entries = ProjectEngine.availability(of: project, items: data.items, lines: data.lines).map { entry in
            StashProjectEntry(position: entry.position, name: entry.name, unit: entry.unit, assembly: entry.assemblyPosition,
                              state: entry.state.title, needed: entry.needed, free: entry.free, shortage: entry.shortage)
        }
        return .found(title: project.title, status: project.status.title, entries: entries,
                      file: ProjectEngine.fileContent(project, items: data.items, lines: data.lines))
    }
}
