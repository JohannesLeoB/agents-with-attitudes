import AppKit
import Core
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

@MainActor
public final class StashHost {
    public let container: ModelContainer
    public let dataset: Dataset
    public let root: URL
    public let app: StashState
    private var rescued: RescuedEntities?

    public init(dataset: Dataset, root: URL, defaults: UserDefaults = .standard) throws {
        self.dataset = dataset
        self.root = root
        let folders = StashSpace.folders(for: dataset, in: root)
        app = StashState(folder: root,
                         images: ImageStore(folder: folders.images), attachments: ItemFileStore(folder: folders.attachments), defaults: defaults)
        app.datasetName = dataset.name
        app.datasetID = dataset.id
        let storeURL = root.appendingPathComponent(dataset.store)
        StashSettings.migrate(defaults)
        let schema = DatasetFileEngine.schema
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        rescued = EntityRescueStore.read(storeURL: storeURL)
        container = try ModelContainer(for: schema, configurations: [configuration])
    }

    func restoreRescued() {
        guard let rescued = rescued.take() else { return }
        EntityRescueStore.restore(rescued, into: context)
    }

    public var context: ModelContext { container.mainContext }

    public func undo() -> Bool { app.undoLast() }

    public func rename(_ name: String) { app.datasetName = name }

    public func reportSource(_ result: SourceResult, pack: String? = nil) {
        var parts = [Phrase("stash.source.read.entries", count: result.entries)]
        if result.images > 0 { parts.append(Phrase("stash.source.read.images", count: result.images)) }
        if result.relations > 0 { parts.append(Phrase("stash.source.read.relations", count: result.relations)) }
        if !result.extras.isEmpty { parts.append(Phrase("stash.source.read.extras", String(result.extras.count))) }
        if let pack { parts.append(Phrase("stash.source.read.pack", pack)) }
        if let unstored = SyncSummary.unloaded(result.unstored) { parts.append(unstored) }
        app.notify(.joined(parts))
    }

    public func failSave(_ error: any Error, key: String = ModelContext.saveFailedKey) {
        let title = Phrase(key)
        app.failure = title.key
        app.fail(error, title: title)
    }

    public func addItem(named name: String) {
        let items: [Item]
        do {
            items = try context.fetch(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.position)]))
        } catch {
            let title = Phrase("stash.read.failed")
            app.failure = title.key
            return app.fail(error, title: title)
        }
        var filter = SidebarFilter.all
        if case .items(let current) = app.workspace { filter = current }
        ItemStore.add(items: items, filter: filter, name: name, context: context, app: app)
    }

    public var supportDirectory: URL { root }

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
    public func perform(_ change: StashChange) -> Result<Phrase, StashChangeFailure> {
        do {
            let done = try apply(change)
            app.notify(.joined([Phrase("stash.assistant.done"), done], separator: " "))
            return .success(done)
        } catch {
            return .failure(StashChangeFailure(phrase: Phrase(error)))
        }
    }

    private func item(_ position: Int) throws -> Item {
        let found = try context.fetch(FetchDescriptor<Item>(predicate: #Predicate { $0.position == position }))
        guard let item = found.first else { throw StashError("stash.error.positionGone", String(position)) }
        return item
    }

    private func apply(_ change: StashChange) throws -> Phrase {
        switch change {
        case .book(let position, let delta, let reason):
            let item = try item(position)
            try StockEngine.adjust(item, by: delta, reason: reason, text: StashText.string("stash.assistant.actor"), context: context)
            return Phrase("stash.assistant.booked", String(position), (delta > 0 ? "+" : "") + String(delta), item.quantityText)
        case .setStock(let position, let target, let reason):
            let item = try item(position)
            try StockEngine.set(item, to: target, reason: reason ?? .correction, text: StashText.string("stash.assistant.actor"), context: context)
            return Phrase("stash.assistant.set", String(position), item.quantityText)
        case .basket(let position, let quantity, let name):
            let item = try item(position)
            let title = name.isEmpty ? StashText.string("stash.assistant.actor") : name
            let baskets = try context.fetch(FetchDescriptor<Basket>())
            let basket = baskets.first { $0.name.localizedCaseInsensitiveCompare(title) == .orderedSame } ?? BasketStore.create(named: title, context: context)
            BasketStore.add(item, to: basket, qty: max(1, quantity), context: context)
            return Phrase("stash.assistant.basketed", String(position), String(max(1, quantity)), basket.name)
        case .create(let fields, let quantity, let source):
            let items = try context.fetch(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.position)]))
            let item = ItemStore.fresh(after: items, status: .active)
            try StashFieldEngine.write(fields, to: item)
            if let source { OriginEngine.take(fields.keys, from: source, into: item) }
            item.quantity = max(0, quantity ?? 0)
            try context.change { context.insert(item) }
            app.select(item.position)
            return Phrase("stash.assistant.created", String(item.position), item.name)
        case .update(let position, let fields, let source):
            let item = try item(position)
            try context.change {
                try StashFieldEngine.write(fields, to: item)
                if let source { OriginEngine.take(fields.keys, from: source, into: item) }
            }
            return Phrase("stash.assistant.updated", String(position), fields.keys.sorted().joined(separator: ", "))
        case .status(let position, let raw):
            let item = try item(position)
            guard let status = ItemStatus(stored: raw.lowercased()) else { throw StashError("stash.error.statusUnknown", raw) }
            try context.change { item.status = status }
            return Phrase("stash.assistant.status." + status.rawValue, String(position))
        case .delete(let position):
            let item = try item(position)
            let name = item.name
            guard item.status.allowsDelete else { throw StashError("stash.error.deleteBlocked." + item.status.rawValue, String(position)) }
            ItemStore.delete(item, context: context, app: app)
            return Phrase("stash.assistant.deleted", String(position), name)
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
        app.clearPicked()
    }
}

extension StashHost {
    public func itemDetail(position: Int) -> StashItemDetail? {
        let items = (try? context.fetch(FetchDescriptor<Item>(predicate: #Predicate { $0.position == position }))) ?? []
        return StashQuery.snapshotOutsideFieldTable(position: position, items: items)
    }

    public func links(of position: Int, kind: String?, limit: Int, say: (String) -> String) -> [StashLinkLine] {
        let items = (try? context.fetch(FetchDescriptor<Item>())) ?? []
        let relations = (try? context.fetch(FetchDescriptor<Relation>())) ?? []
        return StashQuery.links(position: position, kind: kind, items: items, relations: relations, limit: limit, say: say)
    }
}

extension StashHost {
    private func fetchAll() -> (items: [Item], projects: [Project], lines: [ProjectLine]) {
        ((try? context.fetch(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.position)]))) ?? [],
         (try? context.fetch(FetchDescriptor<Project>(sortBy: [SortDescriptor(\.created)]))) ?? [],
         (try? context.fetch(FetchDescriptor<ProjectLine>())) ?? [])
    }

    public func reorder(limit: Int, reason: (ReorderLine.Reason) -> String) -> [StashReorderLine] {
        let data = fetchAll()
        let shortages = ProjectEngine.shortages(items: data.items, projects: data.projects, lines: data.lines)
        return ReorderEngine.lines(items: data.items, projectShortages: shortages).prefix(limit).map { line in
            StashReorderLine(position: line.position, name: line.name, unit: line.unit, quantity: line.quantity, minimum: line.minimum,
                             target: line.target, suggested: line.suggested, projectShortage: line.projectShortage,
                             reason: reason(line.reason), link: line.link)
        }
    }

    public func reorderFile(reason: (ReorderLine.Reason) -> String) -> String {
        let data = fetchAll()
        let shortages = ProjectEngine.shortages(items: data.items, projects: data.projects, lines: data.lines)
        let lines = ReorderEngine.lines(items: data.items, projectShortages: shortages)
        return CSV.text(header: ReorderEngine.header, rows: ReorderEngine.rows(lines, reason: reason))
    }

    public func projectSummaries(say: (String) -> String) -> [StashProjectSummary] {
        let data = fetchAll()
        return data.projects.map { project in
            let entries = ProjectEngine.availability(of: project, items: data.items, lines: data.lines)
            return StashProjectSummary(name: project.name, number: project.number, status: say(project.status.key), lines: entries.count,
                                       shortages: entries.filter { $0.shortage > 0 }.count)
        }
    }

    public func plan(project query: String, say: (String) -> String) -> StashPlan {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        guard !needle.isEmpty else { return .notFound }
        let data = fetchAll()
        func fold(_ text: String) -> String { text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current) }
        let exact = data.projects.filter { fold($0.name) == needle || fold($0.number) == needle }
        let unnamed = say("stash.unnamed")
        let hits = exact.isEmpty ? data.projects.filter { fold($0.title(unnamed: unnamed)).contains(needle) } : exact
        guard let project = hits.first else { return .notFound }
        if hits.count > 1 { return .ambiguous(hits.map { $0.title(unnamed: unnamed) }) }
        let entries = ProjectEngine.availability(of: project, items: data.items, lines: data.lines).map { entry in
            StashProjectEntry(position: entry.position, name: entry.name, unit: entry.unit, assembly: entry.assemblyPosition,
                              state: say(entry.state.key), needed: entry.needed, free: entry.free, shortage: entry.shortage)
        }
        return .found(title: project.title(unnamed: unnamed), status: say(project.status.key), entries: entries,
                      file: ProjectEngine.fileContent(project, items: data.items, lines: data.lines) { say($0.key) })
    }
}
