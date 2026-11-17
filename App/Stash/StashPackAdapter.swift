import Assistant
import Stash

final class StashPackAdapter: PackPort, @unchecked Sendable {
    let fallback: DatasetShelf

    init(fallback: DatasetShelf) {
        self.fallback = fallback
    }

    @MainActor private var shelf: DatasetShelf { DatasetShelf.active ?? fallback }

    func knowledge() async -> ActiveKnowledge? {
        await MainActor.run {
            shelf.knowledge().map { found in
                ActiveKnowledge(dataset: found.dataset, packs: found.packs.map {
                    PackKnowledge(pack: $0.pack, title: $0.title, version: $0.version, text: $0.text)
                })
            }
        }
    }

    func handout(pack: String?, vehicle: String?) async -> HandoutOutcome {
        await MainActor.run { Self.outcome(shelf.handout(pack: pack, vehicle: vehicle)) }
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
