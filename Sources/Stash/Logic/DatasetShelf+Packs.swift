import Core
import Foundation

extension DatasetShelf {
    public var installedPacks: [PackInfo] {
        _ = packStamp
        return loadedPacks.map(\.info)
    }

    public static func installed() -> [PackInfo] {
        PackStore.packs(root: AppPaths.packsDir).map(\.info)
    }

    public func refreshPacks() {
        packCache = packsRoot.map { PackStore.packs(root: $0) } ?? []
        packStamp += 1
        for host in hosts.values { equip(host) }
    }

    public func packs(of id: String) -> [String] {
        datasets.first { $0.id == id }?.packs ?? []
    }

    public func setPack(_ pack: String, active: Bool, in id: String) {
        let name = loadedPacks.first { $0.named(pack) }?.id ?? pack
        update(id) { dataset in
            let others = dataset.packs.filter { $0.caseInsensitiveCompare(name) != .orderedSame }
            dataset.packs = active ? others + [name] : others
        }
    }

    public func knowledge() -> (dataset: String, packs: [PackKnowledgeText])? {
        let current = dataset
        let found = active(in: current).compactMap { pack in
            pack.text(pack.knowledgeFile).map { PackKnowledgeText(pack: pack.id, title: pack.title, version: pack.version, text: $0) }
        }
        return found.isEmpty ? nil : (current.name, found)
    }

    public func knowledge(of names: [String]) -> [PackKnowledgeText] {
        loadedPacks.filter { pack in names.contains { pack.named($0) } }.compactMap { pack in
            pack.text(pack.knowledgeFile).map { PackKnowledgeText(pack: pack.id, title: pack.title, version: pack.version, text: $0) }
        }
    }

    public func handout(pack name: String?, vehicle wanted: String?) -> PackHandoutResult {
        let installed = loadedPacks
        let chosen: Pack
        if let name, !name.trimmingCharacters(in: .whitespaces).isEmpty {
            guard let match = installed.first(where: { $0.named(name.trimmingCharacters(in: .whitespaces)) }) else {
                return .unknownPack(name, installed: installed.map(\.id))
            }
            chosen = match
        } else {
            let candidates = active(in: dataset)
            if candidates.count == 1 {
                chosen = candidates[0]
            } else if candidates.isEmpty, installed.count == 1 {
                chosen = installed[0]
            } else {
                return .noPack(installed: (candidates.isEmpty ? installed : candidates).map(\.id))
            }
        }
        let vehicles = chosen.usableVehicles
        var vehicle: String?
        var vehicleText: String?
        if let wanted, !wanted.trimmingCharacters(in: .whitespaces).isEmpty {
            guard let match = chosen.vehicle(named: wanted.trimmingCharacters(in: .whitespaces)),
                  let text = chosen.text(chosen.vehicles[match]) else {
                return .unknownVehicle(wanted, vehicles: vehicles)
            }
            vehicle = match
            vehicleText = text
        }
        let target = dataset
        guard let base = chosen.text(chosen.handoutFile) ?? chosen.text(chosen.knowledgeFile) else {
            return .ready(PackHandoutText(pack: chosen.id, title: chosen.title, version: chosen.version, vehicle: vehicle, order: "",
                                          target: target.name, text: "", vehicles: vehicles))
        }
        let issued = Date()
        let made: (String) -> PackOrder = { id in
            PackOrder(order: id, pack: chosen.id, version: chosen.version, format: chosen.orderFormat, target: target.name,
                      dataset: target.id, vehicle: vehicle, issued: issued)
        }
        guard let order = PackOrderStore.record(made, in: space.root) else { return .unrecorded(chosen.title) }
        return .ready(PackHandoutText(pack: chosen.id, title: chosen.title, version: chosen.version, vehicle: vehicle,
                                      order: order.order, target: target.name,
                                      text: PackHandoutEngine.compose(base: base, order: order, vehicle: vehicleText), vehicles: vehicles))
    }

    public func source(of id: String) -> DatasetSource? {
        guard let dataset = datasets.first(where: { $0.id == id }),
              let mapping = SourceImportStore.loadProfile(dataset, root: space.root) else { return nil }
        let file = folders(for: dataset).profile
        let read = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date
        return DatasetSource(name: mapping.source, table: mapping.table, columns: mapping.columns.count, read: read)
    }

    public func profile(of id: String) -> SourceMapping? {
        guard let dataset = datasets.first(where: { $0.id == id }) else { return nil }
        return SourceImportStore.loadProfile(dataset, root: space.root)
    }

    public func saveProfile(_ mapping: SourceMapping, for id: String) {
        guard let dataset = datasets.first(where: { $0.id == id }) else { return }
        SourceImportStore.saveProfile(mapping, dataset: dataset, root: space.root)
        guard let host = hosts[id] else { return }
        host.app.profile = mapping
        equip(host)
    }

    public func imagesFolder(of id: String) -> URL {
        folders(for: datasets.first { $0.id == id } ?? space.first).images
    }

    public func use(gait: Gait) {
        self.gait = gait
        for host in hosts.values { equip(host) }
    }

    public var loadedPacks: [Pack] {
        if let packCache { return packCache }
        let loaded = packsRoot.map { PackStore.packs(root: $0) } ?? []
        packCache = loaded
        return loaded
    }

    public func active(in dataset: Dataset) -> [Pack] {
        guard !dataset.packs.isEmpty else { return [] }
        let installed = loadedPacks
        return dataset.packs.compactMap { name in installed.first { $0.id.caseInsensitiveCompare(name) == .orderedSame } }
    }

    public func checks(for dataset: Dataset) -> [PackCheck] {
        active(in: dataset).flatMap(\.checks)
    }

    public func equip(_ host: StashHost) {
        let id = host.dataset.id
        let current = datasets.first { $0.id == id } ?? host.dataset
        let image = host.app.profile?.column(for: .image)
        let checks = checks(for: current).map { $0.reading(image: image) }
        if host.app.checks != checks { host.app.checks = checks }
        host.app.stage.tempo = DragTempo(gait)
    }

    public func update(_ id: String, _ change: (inout Dataset) -> Void) {
        guard let index = datasets.firstIndex(where: { $0.id == id }) else { return }
        var next = datasets[index]
        change(&next)
        guard next != datasets[index] else { return }
        datasets[index] = next
        store.save(datasets)
        if let host = hosts[id] { equip(host) }
    }

    public func adopt(_ pack: String?, in id: String) -> String? {
        guard let pack, !pack.isEmpty else { return nil }
        if !loadedPacks.contains(where: { $0.named(pack) }) { refreshPacks() }
        guard let found = loadedPacks.first(where: { $0.named(pack) }) else { return nil }
        if !packs(of: id).contains(where: { $0.caseInsensitiveCompare(found.id) == .orderedSame }) {
            setPack(found.id, active: true, in: id)
        }
        return found.title
    }
}
