import AppKit
import Chrome
import Design
import Shell
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

@MainActor
public final class StashHost {
    public let container: ModelContainer
    public let dataset: StashDataset
    public let root: URL
    public let app = AppState()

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

    public func undo() -> Bool { app.undoLast() }

    public var title: String { dataset.name }

    public func rename(_ name: String) { app.datasetName = name }

    public func reportSource(_ result: SourceResult, pack: String? = nil) {
        var parts = ["\(result.entries) Einträge"]
        if result.images > 0 { parts.append("\(result.images) Bilder") }
        if result.relations > 0 { parts.append("\(result.relations) Beziehungen") }
        if !result.extras.isEmpty { parts.append("\(result.extras.count) weitere Felder") }
        let adopted = pack.map { " \u{00B7} Pack \u{201E}\($0)\u{201C} aktiv" } ?? ""
        app.notify("Eingelesen: " + parts.joined(separator: ", ") + adopted)
    }

    public func failSave(_ error: Error) {
        let title = "Speichern fehlgeschlagen"
        app.failure = title
        app.fail(error, title: title)
    }

    public func addItem() {
        let items = (try? context.fetch(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.position)]))) ?? []
        var filter = SidebarFilter.all
        if case .items(let current) = app.workspace { filter = current }
        ItemStore.add(items: items, filter: filter, context: context, app: app)
    }

    public var supportDirectory: URL { root }

    public var proposalsDirectory: URL { AppPaths.proposalsDir }

    public var recognizer: ItemRecognizer? {
        get { app.recognizer }
        set { app.recognizer = newValue }
    }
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
            BasketStore.add(item, to: basket, qty: max(1, quantity), context: context)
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
        case .create(let fields, let quantity, let source):
            let items = (try? context.fetch(FetchDescriptor<Item>())) ?? []
            let item = Item(position: (items.map(\.position).max() ?? 0) + 1)
            item.status = .active
            item.container = items.last?.container ?? ""
            try StashFieldEngine.write(fields, to: item)
            if let source { OriginEngine.take(fields.keys, from: source, into: item) }
            item.quantity = max(0, quantity ?? 0)
            context.insert(item)
            try context.save()
            app.select(item.position)
            return "Pos \(item.position) \(item.name) angelegt"
        case .update(let position, let fields, let source):
            let item = try item(position)
            try StashFieldEngine.write(fields, to: item)
            if let source { OriginEngine.take(fields.keys, from: source, into: item) }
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
            ItemStore.delete(item, context: context, app: app)
            return "Pos \(position) \(name) gelöscht"
        }
    }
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
