import Foundation

extension PlanEngine {
    static let packPrefix = "pack/"

    public static func packLibrary(_ pack: KitchenPack?) -> [LibraryCabinet] {
        guard let pack else { return [] }
        let kinds = CabinetKind.allCases.compactMap { kind -> LibraryCabinet? in
            guard let own = pack.kinds[kind.rawValue] else { return nil }
            let mount: CabinetMount = own.mount == floorMount ? (own.carries == true ? .tall : .floor) : .wall
            return LibraryCabinet(id: packPrefix + kind.rawValue, name: own.name, code: kind.rawValue, kind: own.name, mount: mount,
                                  width: Int(own.width.rounded()), height: nil, depth: nil, fronts: [], appliance: "", library: "",
                                  group: Appliance(rawValue: own.front) == nil ? CabinetGroup(mount) : .appliance, form: kind)
        }
        let width = pack.kinds[CabinetKind.base.rawValue].map { Int($0.width.rounded()) }
        let devices = Appliance.allCases.compactMap { device -> LibraryCabinet? in
            guard let own = pack.appliance[device.rawValue], !pack.kinds.values.contains(where: { $0.front == device.rawValue }) else { return nil }
            return LibraryCabinet(id: packPrefix + device.rawValue, name: own.name, code: device.rawValue, kind: own.name, mount: .floor,
                                  width: width, height: nil, depth: nil, fronts: [], appliance: own.name, library: "", group: .appliance, form: .base)
        }
        return kinds + devices
    }

    public static func width(_ cabinet: LibraryCabinet, packs: DrawingPacks) -> Int? {
        cabinet.width ?? packs.kitchen?.kinds[cabinet.form.rawValue].map { Int($0.width.rounded()) }
    }

    public static func figure(_ token: String, setup: DrawingSetup, packs: DrawingPacks, library: [LibraryCabinet]) -> [Face2D] {
        guard let built = (try? parts(Zone(segments: token), setup: setup, packs: packs, library: library)) ?? nil else { return [] }
        return (try? Projection.faces(built.parts, spec: ViewSpec(kind: .iso))) ?? []
    }

    public static func pieces(_ zone: Zone, at index: Int, in zoneIndex: Int, setup: DrawingSetup, packs: DrawingPacks,
                              library: [LibraryCabinet]) -> Kitchen? {
        let prefix = prefix(zoneIndex)
        guard var built = (try? parts(zone, setup: setup, packs: packs, library: library, prefix: prefix)) ?? nil else { return nil }
        let owned = { (id: String) in Kitchen.slot(id, prefix: prefix)?.item == index }
        built.parts = built.parts.filter { owned($0.id) }
        built.units = built.units.filter { owned($0.id) }
        return built
    }
}
