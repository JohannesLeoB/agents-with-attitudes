import CoreGraphics
import Foundation

extension PlanEngine {
    public static func prefix(_ index: Int) -> String { zonePrefix + String(index) }

    public static func kitchen(_ zone: Zone, library: [LibraryCabinet] = [], prefix: String = "", pack: KitchenPack? = nil) -> KitchenSpec? {
        let segments = zone.parsed
        guard !segments.isEmpty else { return nil }
        let items = segments.enumerated().map { index, segment in
            cabinet(segment, fits: zone.compartments(at: index), library: library, pack: pack)
        }
        return KitchenSpec(runs: [KitchenRun(origin: KitchenPoint(x: 0, y: 0), turn: 0, items: items)], prefix: prefix.isEmpty ? nil : prefix)
    }

    public static func pack(_ base: KitchenPack, elevation: Elevation) -> KitchenPack {
        var pack = base
        if elevation.plinth > 0 { pack.heights.plinth = Double(elevation.plinth) }
        if elevation.carcass > 0 { pack.heights.carcass = Double(elevation.carcass) }
        for (key, kind) in pack.kinds where elevation.carcass > 0 && kind.mount == floorMount && kind.worktop == true {
            pack.kinds[key]?.height = Double(elevation.carcass)
        }
        if elevation.worktop > 0 { pack.heights.worktop = Double(elevation.worktop) }
        return pack
    }

    public static func parts(_ zone: Zone, setup: DrawingSetup, packs: DrawingPacks, library: [LibraryCabinet] = [],
                             prefix: String = "") throws -> Kitchen? {
        guard let base = packs.kitchen else { return nil }
        let own = pack(base, elevation: setup.elevation)
        guard let spec = kitchen(zone, library: library, prefix: prefix, pack: own) else { return nil }
        return try Kitchen.generate(spec, pack: own)
    }

    static let toneScale = 255.0
    static let floorMount = "floor"
    static let zonePrefix = "z"
    static let frontRole = "front"

    public static func tone(red: Double, green: Double, blue: Double) -> String {
        func byte(_ value: Double) -> Int { Int((min(1, max(0, value)) * toneScale).rounded()) }
        return String(format: "#%02x%02x%02x", byte(red), byte(green), byte(blue))
    }

    public static func drawnZones(_ variant: Variant) -> [Zone] {
        variant.zones.filter { !$0.parsed.isEmpty }
    }

    public static func rowSize(_ sheet: SheetTemplate, rows: Int) -> CGSize {
        let count = Double(max(rows, 1))
        let height = (sheet.drawingHeight - sheet.gap * (count * 2 - 1)) / count
        return CGSize(width: max(sheet.drawingWidth, 0), height: max(height, 0))
    }

    public static func scale(_ variant: Variant, setup: DrawingSetup, packs: DrawingPacks, library: [LibraryCabinet] = [], layout: String? = nil) -> Int? {
        guard setup.sheet.drawable, packs.drawable else { return nil }
        let size = rowSize(setup.sheet, rows: drawnZones(variant).count)
        return drawingScale(variant, setup: setup, packs: packs, library: library, layout: layout, size: size).map { Int($0) }
    }

    public static func drawingScale(_ variant: Variant, setup: DrawingSetup, packs: DrawingPacks, library: [LibraryCabinet] = [],
                                    layout: String? = nil, size: CGSize) -> Double? {
        guard let template = packs.template,
              let front = packs.layout(layout)?.cells.first(where: { $0.view != .iso && $0.view != .perspective }) else {
            return nil
        }
        let extents = variant.zones.compactMap { zone in
            (try? parts(zone, setup: setup, packs: packs, library: library)).flatMap { $0 }.map { Projection.extent($0.parts, front.view) }
        }
        guard !extents.isEmpty else { return nil }
        let room = CGSize(width: Double(size.width) * front.width - 2 * template.band,
                          height: Double(size.height) * front.height - 2 * template.band)
        let steps = template.scales.filter { $0 > 0 }.sorted()
        return steps.first { step in
            extents.allSatisfy { Double($0.width) / step <= Double(room.width) && Double($0.height) / step <= Double(room.height) }
        } ?? steps.last
    }

    public static func drawing(_ zone: Zone, setup: DrawingSetup, packs: DrawingPacks, library: [LibraryCabinet] = [], prefix: String = "",
                               layout: String? = nil, size: CGSize, scale: Double?, look: ViewSpec, style: IsoStyle?, dimensions: Bool,
                               fonts: SheetFonts, hidden: Set<String> = []) throws -> Sheet? {
        guard var ci = packs.ci, var template = packs.template,
              var built = try parts(zone, setup: setup, packs: packs, library: library, prefix: prefix) else {
            return nil
        }
        if !hidden.isEmpty {
            built.parts.removeAll { hidden.contains($0.id) }
            built.units.removeAll { unit in (unit.front + unit.body).contains(where: hidden.contains) }
            guard !built.parts.isEmpty else { return nil }
        }
        for (key, tone) in packs.kitchen?.tints ?? [:] where ci.tints[key] == nil { ci.tints[key] = tone }
        template.width = Double(size.width)
        template.height = Double(size.height)
        template.frame = TemplatePack.Insets(left: 0, top: 0, right: 0, bottom: 0)
        var view = look
        view.distance = packs.perspective * built.parts.reduce(0) { max($0, $1.w, $1.d, $1.h) }
        var request = Request(parts: built.parts, ci: ci, template: template, project: [:], layout: .threeView, iso: view,
                              dimensions: dimensions, style: style, fonts: fonts)
        request.units = built.units
        request.widthRoles = roles(packs.widthChain, packs: packs)
        request.heightRoles = roles(packs.heightChain, packs: packs)
        let cells = (packs.layout(layout)?.cells ?? []).enumerated().map { index, cell in
            let flat = cell.view != .iso && cell.view != .perspective
            return Cell(id: "c" + String(index), view: cell.view,
                        frame: CGRect(x: cell.x * Double(size.width), y: cell.y * Double(size.height),
                                      width: cell.width * Double(size.width), height: cell.height * Double(size.height)),
                        scale: flat ? scale : nil, dims: flat && dimensions)
        }
        var composer = Composer(request, frame: false)
        try composer.board(cells)
        return composer.sheet
    }

    public static func fronts(_ variant: Variant, setup: DrawingSetup, packs: DrawingPacks, library: [LibraryCabinet] = []) -> [DrawingFront] {
        guard let role = packs.kitchen?.roles[frontRole] else { return [] }
        return variant.zones.enumerated().flatMap { index, zone -> [DrawingFront] in
            let prefix = prefix(index)
            let built = (try? parts(zone, setup: setup, packs: packs, library: library, prefix: prefix)).flatMap { $0 }
            return (built?.parts ?? []).filter { $0.role == role }.map { part in
                DrawingFront(id: part.id, zone: index, cabinet: Kitchen.slot(part.id, prefix: prefix)?.item ?? 0, name: part.name)
            }
        }
    }

    static func roles(_ keys: [String], packs: DrawingPacks) -> Set<String>? {
        let found = Set(keys.compactMap { packs.kitchen?.roles[$0] })
        return found.isEmpty ? nil : found
    }

    static func cabinet(_ segment: Segment, fits: [Compartment], library: [LibraryCabinet], pack: KitchenPack? = nil) -> Cabinet {
        let width = Double(segment.width)
        if !segment.code.isEmpty, let own = library.first(where: { $0.code == segment.code }) {
            let height = own.height.map(Double.init)
            let room = height ?? pack?.kinds[own.form.rawValue]?.height
            let device = pack.flatMap { appliance(own.appliance, in: $0) }
            var fronts = own.fronts.enumerated().map { index, band in
                front(band.kind, height: index < own.fronts.count - 1 ? room.map { $0 * band.share } : nil, device: device)
            }
            if let device, let pack, !fronts.contains(where: { $0.appliance == device }), pack.kinds[own.form.rawValue]?.front != device.rawValue {
                let fixed = pack.appliance[device.rawValue]
                if fixed?.inlay != nil {
                    fronts.insert(Front(type: .appliance, appliance: device), at: 0)
                    if fronts.count == 1 { fronts.append(Front(type: .door)) }
                } else if fronts.isEmpty {
                    fronts = [Front(type: .appliance, appliance: device)] + ((fixed?.height ?? 0) > 0 ? [Front(type: .door)] : [])
                }
            }
            return Cabinet(kind: own.form, width: width, height: height, depth: own.depth.map(Double.init), fronts: fronts.isEmpty ? nil : fronts,
                           name: own.name)
        }
        return Cabinet(kind: .base, width: width, fronts: fronts(segment, fits: fits))
    }

    static func appliance(_ name: String, in pack: KitchenPack) -> Appliance? {
        let wanted = name.trimmingCharacters(in: .whitespaces).lowercased()
        guard !wanted.isEmpty else { return nil }
        return Appliance.allCases.first { device in
            device.rawValue == wanted || pack.appliance[device.rawValue]?.name.lowercased() == wanted
        }
    }

    static func front(_ kind: FrontKind, height: Double?, device: Appliance? = nil) -> Front {
        switch kind {
        case .door: Front(type: .door, height: height)
        case .drawer: Front(type: .drawers, count: 1, height: height)
        case .open: Front(type: .open, height: height)
        case .appliance: device.map { Front(type: .appliance, appliance: $0, height: height) } ?? Front(type: .open, height: height)
        }
    }

    static func fronts(_ segment: Segment, fits: [Compartment]) -> [Front]? {
        if !fits.isEmpty {
            return fits.map { fit in
                switch fit.kind {
                case .drawer: Front(type: .drawers, count: max(1, fit.count))
                case .shelves: Front(type: .door)
                case .open, .appliance: Front(type: .open)
                }
            }
        }
        switch segment.kind {
        case .plain: return nil
        case .door: return [Front(type: .door)]
        case .drawers: return [Front(type: .drawers, count: max(1, segment.count))]
        case .sink: return [Front(type: .appliance, appliance: .sink), Front(type: .door)]
        case .dishwasher: return [Front(type: .appliance, appliance: .dishwasher)]
        }
    }
}
