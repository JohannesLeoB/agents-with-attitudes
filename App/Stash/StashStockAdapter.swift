import Chrome
import Assistant
import Stash

final class StashStockAdapter: StashStockPort, @unchecked Sendable {
    let home: DatasetShelf?
    private let texts = Texts()

    init(home: DatasetShelf?) {
        self.home = home
    }

    @MainActor private var shelf: DatasetShelf? { DatasetShelf.active ?? home }

    @MainActor private var here: String? { shelf.map { $0.space.id + "/" + $0.dataset.id } }

    @MainActor private var host: StashHost? { shelf?.current }

    func place() async -> String? {
        await MainActor.run { here }
    }

    func search(_ query: String, limit: Int) async -> [StockLine] {
        await MainActor.run { host?.snapshots(matching: query, limit: limit).map(Self.line) ?? [] }
    }

    func perform(_ change: StockChange) async -> ProposalOutcome {
        if change.kind == .project { return .failed(texts.string("stash.assistant.projectViaCart")) }
        guard let request = Self.request(change) else { return .failed(texts.string("stash.assistant.noPosition")) }
        return await MainActor.run {
            guard let shelf, let here else { return .failed(texts.string("stash.assistant.noStash")) }
            let host = shelf.current
            let name = shelf.dataset.name
            guard change.fits(here) else { return .failed(texts.format("stash.assistant.switched", name)) }
            switch host.perform(request) {
            case .success(let done): return .done(name + ": " + texts.say(done))
            case .failure(let failure): return .failed(name + ": " + texts.say(failure.phrase))
            }
        }
    }

    private static func request(_ change: StockChange) -> StashChange? {
        let amount = change.amount ?? 1
        if change.kind == .create {
            return .create(fields: change.fields, quantity: change.amount ?? change.fields[StashFieldEngine.quantity].flatMap { Int($0) },
                           source: change.source)
        }
        guard let position = change.position else { return nil }
        return switch change.kind {
        case .book: .book(position: position, delta: amount, reason: change.reason.flatMap(StockReason.init(rawValue:)))
        case .setStock: .setStock(position: position, to: amount, reason: change.reason.flatMap(StockReason.init(rawValue:)))
        case .basket: .basket(position: position, quantity: amount, name: change.target)
        case .update: .update(position: position, fields: change.fields, source: change.source)
        case .status: .status(position: position, to: change.target)
        case .delete: .delete(position: position)
        case .create, .project: nil
        }
    }

    func show(positions: [Int]) async -> Int {
        await MainActor.run { host?.show(positions: positions) ?? 0 }
    }

    func belowMinimum(limit: Int) async -> [StockLine] {
        await MainActor.run { host?.snapshotsBelowMinimum(limit: limit).map(Self.line) ?? [] }
    }

    func detail(position: Int) async -> StockDetail? {
        await MainActor.run { host?.itemDetail(position: position).map(Self.detail) }
    }

    func links(of position: Int, kind: String?, limit: Int) async -> [StockLink] {
        await MainActor.run { host?.links(of: position, kind: kind, limit: limit, say: texts.string).map(Self.link) ?? [] }
    }

    private static func line(_ snapshot: StashSnapshot) -> StockLine {
        StockLine(position: snapshot.position, name: snapshot.name, quantity: snapshot.quantity, unit: snapshot.unit,
                  minimum: snapshot.minimum, container: snapshot.container, category: snapshot.category)
    }

    private static func detail(_ item: StashItemDetail) -> StockDetail {
        StockDetail(position: item.position, name: item.name, quantity: item.quantity, unit: item.unit, minimum: item.minimum,
                    container: item.container, category: item.category, subcategory: item.subcategory,
                    manufacturer: item.manufacturer, modelType: item.modelType, voltageV: item.voltageV, currentA: item.currentA,
                    electricalNote: item.electricalNote, dimensions: item.dimensions, pitchMM: item.pitchMM, tags: item.tags,
                    extras: item.extras, material: item.material, color: item.color,
                    deletable: item.deletable)
    }

    private static func link(_ line: StashLinkLine) -> StockLink {
        StockLink(kind: line.kind, label: line.label, position: line.position, name: line.name, note: line.note, outgoing: line.outgoing)
    }
}

extension StashStockAdapter {
    func reorder(limit: Int) async -> [StockReorder] {
        await MainActor.run {
            host?.reorder(limit: limit, reason: { texts.string($0.key) }).map {
                StockReorder(position: $0.position, name: $0.name, unit: $0.unit, quantity: $0.quantity, minimum: $0.minimum, target: $0.target,
                             suggested: $0.suggested, projectShortage: $0.projectShortage, reason: $0.reason, link: $0.link)
            } ?? []
        }
    }

    func reorderFile() async -> String {
        await MainActor.run { host?.reorderFile { texts.string($0.key) } ?? "" }
    }

    func projects() async -> [StockProject] {
        await MainActor.run {
            host?.projectSummaries(say: texts.string).map {
                StockProject(name: $0.name, number: $0.number, status: $0.status, lines: $0.lines, shortages: $0.shortages)
            } ?? []
        }
    }

    func needs(project: String) async -> StockNeeds {
        await MainActor.run {
            guard let host else { return .notFound }
            switch host.plan(project: project, say: texts.string) {
            case .notFound: return .notFound
            case .ambiguous(let titles): return .ambiguous(titles)
            case .found(let title, let status, let entries, let file):
                return .found(title: title, status: status, entries: entries.map {
                    StockNeedsEntry(position: $0.position, name: $0.name, unit: $0.unit, assembly: $0.assembly, state: $0.state,
                                   needed: $0.needed, free: $0.free, shortage: $0.shortage)
                }, file: file)
            }
        }
    }
}
