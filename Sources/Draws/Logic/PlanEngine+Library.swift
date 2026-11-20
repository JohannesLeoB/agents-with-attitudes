import Foundation

extension PlanEngine {
    static let packPrefix = "pack/"

    public static func packLibrary(_ pack: KitchenSetup?) -> [LibraryCabinet] {
        guard let pack else { return [] }
        let kinds = CabinetKind.allCases.compactMap { kind -> LibraryCabinet? in
            guard let own = pack.kinds[kind.rawValue] else { return nil }
            let mount: CabinetMount = own.mount == .floor ? (own.carries == true ? .tall : .floor) : .wall
            return LibraryCabinet(id: packPrefix + kind.rawValue, name: own.name, code: kind.rawValue, groupName: own.name, mount: mount,
                                  width: Int(own.width.rounded()), height: nil, depth: nil, fronts: [], appliance: "", library: "",
                                  group: Appliance(rawValue: own.front) == nil ? CabinetGroup(mount) : .appliance, kind: kind)
        }
        let width = pack.kinds[CabinetKind.base.rawValue].map { Int($0.width.rounded()) }
        let devices = Appliance.allCases.compactMap { device -> LibraryCabinet? in
            guard let own = pack.appliance[device.rawValue], !pack.kinds.values.contains(where: { $0.front == device.rawValue }) else { return nil }
            return LibraryCabinet(id: packPrefix + device.rawValue, name: own.name, code: device.rawValue, groupName: own.name, mount: .floor,
                                  width: width, height: nil, depth: nil, fronts: [], appliance: own.name, library: "", group: .appliance, kind: .base)
        }
        return kinds + devices
    }

    public static func width(_ cabinet: LibraryCabinet, packs: DrawingPacks) -> Int? {
        cabinet.width ?? packs.kitchen?.kinds[cabinet.kind.rawValue].map { Int($0.width.rounded()) }
    }

    public static func figure(_ token: String, packs: DrawingPacks, library: [LibraryCabinet]) -> [Face2D] {
        guard let pack = packs.kitchen, var spec = kitchen(Zone(segments: token), library: library, pack: pack),
              let shown = spec.runs.first?.items.first else { return [] }
        var parts: (Kitchen) -> [Part] = { $0.parts }
        if pack.kinds[shown.kind.rawValue]?.mount == .stack,
           let host = CabinetKind.allCases.first(where: { pack.kinds[$0.rawValue]?.carries == true }) {
            spec.runs[0].items.insert(Cabinet(kind: host, width: shown.width), at: 0)
            parts = { built in built.parts.filter { Kitchen.slot($0.id, prefix: "")?.item == 1 } }
        }
        guard let built = try? Kitchen.generate(spec, pack: pack) else { return [] }
        return (try? Projection.faces(parts(built), spec: ViewSpec(kind: .iso))) ?? []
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

    public static func leaves(_ zone: Zone, at index: Int, packs: DrawingPacks, library: [LibraryCabinet]) -> [FrontLeaf] {
        let boxes = boxes(zone, packs: packs, library: library)
        guard let pack = packs.kitchen, boxes.indices.contains(index),
              let built = pieces(zone, at: index, in: 0, setup: .empty, packs: packs, library: library) else { return [] }
        let box = boxes[index]
        guard box.width > 0, box.height > 0 else { return [] }
        let owner = Locus(run: 0, item: index).id(prefix: prefix(0))
        var sides: [String: HingeSide] = [:]
        var drawers = Set<String>()
        for unit in built.units {
            switch unit.motion {
            case .hinge(_, .z, let degrees): for id in unit.front { sides[id] = degrees < 0 ? .left : .right }
            case .slide: drawers.formUnion(unit.front)
            case .hinge: break
            }
        }
        let devices = Set(pack.appliance.values.map(\.material))
        let glass = pack.materials["glass"]
        return built.parts.filter { part in
            guard part.role == pack.roles[frontRole], part.id.hasPrefix(owner) else { return false }
            let rest = part.id.dropFirst(owner.count)
            guard rest.first == "f" else { return false }
            let tail = rest.dropFirst().drop { $0.isNumber }
            return rest.count > 1 && (tail.isEmpty || tail == "a" || tail == "b")
        }.map { part in
            let type: FrontType = drawers.contains(part.id) ? .drawers
                : part.material == glass ? .glass : devices.contains(part.material) ? .appliance : .door
            let frame = CGRect(x: (part.x - box.x) / box.width, y: (box.z + box.height - part.z - part.h) / box.height,
                               width: part.w / box.width, height: part.h / box.height)
            return FrontLeaf(id: part.id, frame: frame, type: type, hinge: sides[part.id], width: part.w, height: part.h)
        }
    }
}
