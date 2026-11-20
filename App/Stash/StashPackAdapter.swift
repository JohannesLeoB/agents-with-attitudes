import Assistant
import Stash

final class StashPackAdapter: PackPort, @unchecked Sendable {
    let home: DatasetShelf?

    init(home: DatasetShelf?) {
        self.home = home
    }

    @MainActor private var shelf: DatasetShelf? { DatasetShelf.active ?? home }
    @MainActor var drawsPacks: () -> [String] = { [] }

    func knowledge() async -> ActiveKnowledge? {
        await MainActor.run {
            guard let shelf else { return nil }
            let found = shelf.knowledge()
            let known = Set(found?.packs.map(\.pack) ?? [])
            let extra = shelf.knowledge(of: drawsPacks()).filter { !known.contains($0.pack) }
            let packs = (found?.packs ?? []) + extra
            guard let label = found?.dataset ?? extra.first?.title, !packs.isEmpty else { return nil }
            return ActiveKnowledge(dataset: label, packs: packs.map {
                PackKnowledge(pack: $0.pack, title: $0.title, version: $0.version, text: $0.text)
            })
        }
    }

    func handout(pack: String?, vehicle: String?) async -> HandoutOutcome {
        await MainActor.run { Self.outcome(shelf?.handout(pack: pack, vehicle: vehicle) ?? .noPack(installed: [])) }
    }

    private static func outcome(_ result: PackHandoutResult) -> HandoutOutcome {
        switch result {
        case .ready(let made):
            .ready(Handout(pack: made.pack, version: made.version, vehicle: made.vehicle, order: made.order, target: made.target,
                           title: made.title, text: made.text), vehicles: made.vehicles)
        case .noPack(let installed): .noPack(installed: installed)
        case .unknownPack(let name, let installed): .unknownPack(name, installed: installed)
        case .unknownVehicle(let name, let vehicles): .unknownVehicle(name, vehicles: vehicles)
        case .unrecorded(let title): .unrecorded(title)
        }
    }
}
