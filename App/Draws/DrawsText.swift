import Chrome
import Core
import Draws
import SwiftUI

struct PlanList: Identifiable {
    let id: String
    let title: String
    let lines: [String]
}

@MainActor
enum DrawsText {
    static func drawingFailed(_ error: any Error, _ appearance: Appearance) -> String {
        let reason = switch error {
        case let kitchen as KitchenError: appearance.format(kitchen.key, arguments: kitchen.arguments)
        case let drawing as DrawingError: appearance.format(drawing.key, arguments: drawing.arguments)
        default: error.localizedDescription
        }
        return appearance.format("draws.plan.drawingFailed", reason)
    }

    static let dash = "\u{2013}"

    static func kind(_ segment: Segment, _ appearance: Appearance) -> String {
        guard segment.kind == .drawers else { return appearance.string(segment.kind.key) }
        return appearance.count(segment.kind.key, segment.count)
    }

    static func meta(count: Int, total: Int, rows: Int = 1, _ appearance: Appearance) -> String {
        let meta = appearance.count("draws.variant.meta", count, Format.number(total))
        return rows > 1 ? meta + " · " + appearance.count("draws.variant.rows", rows) : meta
    }

    static func certaintyKey(_ level: CertaintyDot.Level) -> String {
        switch level {
        case .sure: "draws.certainty.measured"
        case .likely: "draws.certainty.adopted"
        case .guess: "draws.certainty.estimated"
        }
    }

    static func origin(_ origin: ValueOrigin?) -> (level: CertaintyDot.Level, key: String) {
        switch origin {
        case .typed: (.sure, "draws.certainty.given")
        case .sketch: (.sure, "draws.certainty.sketch")
        case .assistant: (.likely, "draws.certainty.assistant")
        case .unknown, nil: (.guess, "draws.certainty.unknown")
        }
    }

    static func variant(_ letter: String, _ appearance: Appearance) -> String {
        appearance.format("draws.variant.name", letter)
    }

    static func zone(_ zone: Zone, at index: Int, _ appearance: Appearance) -> String {
        zone.name.isEmpty ? appearance.format("draws.zone.default", String(index + 1)) : zone.name
    }

    static func change(_ change: ZoneChange, zone name: String, _ appearance: Appearance) -> String {
        guard !change.dropped else { return appearance.format("draws.compare.dropped", name) }
        var parts: [String] = []
        if !change.segments.isEmpty {
            parts.append(appearance.format("draws.compare.segments", change.segments.sorted().map { String($0 + 1) }.joined(separator: ", ")))
        }
        if change.removed > 0 {
            parts.append(appearance.count("draws.compare.removed", change.removed))
        }
        return appearance.format("draws.compare.change", name, parts.joined(separator: ", "))
    }

    static func cabinets(_ count: Int, _ appearance: Appearance) -> String {
        appearance.count("draws.plan.cabinets", count)
    }

    static func fit(_ compartment: Compartment, _ appearance: Appearance) -> String {
        guard compartment.kind.counted else { return appearance.string(compartment.kind.key) }
        return appearance.count(compartment.kind.key, compartment.count)
    }

    static func face(_ segment: Segment, fits: [Compartment]) -> SegmentFace {
        guard fits.isEmpty else {
            return .fitted(fits.map { fit in
                switch fit.kind {
                case .drawer: .drawers(fit.count)
                case .open: .open
                case .shelves: .shelves(fit.count)
                case .appliance: .appliance
                }
            })
        }
        switch segment.kind {
        case .plain, .door: return .door
        case .sink: return .sink
        case .dishwasher: return .appliance
        case .drawers: return .drawers(segment.count)
        }
    }

    static func faces(_ zone: Zone, _ draws: DrawsState) -> [SegmentFace] {
        zone.parsed.indices.map { face(zone, at: $0, draws) }
    }

    static func face(_ zone: Zone, at index: Int, _ draws: DrawsState) -> SegmentFace {
        let leaves = PlanEngine.leaves(zone, at: index, packs: draws.packs, library: draws.library())
        guard leaves.isEmpty else { return face(leaves) }
        let segments = zone.parsed
        return segments.indices.contains(index) ? face(segments[index], fits: zone.compartments(at: index)) : .door
    }

    static func face(_ leaves: [FrontLeaf]) -> SegmentFace {
        .leaves(leaves.map { leaf in
            SegmentLeaf(frame: leaf.frame, kind: leafKind(leaf.type), hinge: leaf.hinge.flatMap { $0 == .left ? .left : $0 == .right ? .right : nil })
        })
    }

    static func leafKind(_ type: FrontType) -> SegmentLeafKind {
        switch type {
        case .door, .open: .door
        case .glass: .glass
        case .drawers: .drawer
        case .appliance: .appliance
        }
    }

    static func kinds(_ draws: DrawsState) -> [(kind: CabinetKind, name: String)] {
        guard let pack = draws.packs.kitchen else { return [] }
        return CabinetKind.allCases.compactMap { kind in pack.kinds[kind.rawValue].map { (kind, $0.name) } }
    }

    static func type(_ draws: DrawsState, at index: Int) -> String {
        let segments = draws.segments
        guard segments.indices.contains(index) else { return "" }
        if draws.zone?.override(at: index).kind == nil, let own = draws.cabinet(segments[index]) { return own.name }
        let kind = draws.cabinet(at: index)?.kind ?? .base
        return draws.packs.kitchen?.kinds[kind.rawValue]?.name ?? ""
    }

    static func label(_ draws: DrawsState, zone: Zone, at index: Int, _ appearance: Appearance) -> String {
        let segments = zone.parsed
        guard segments.indices.contains(index) else { return "" }
        let override = zone.override(at: index)
        if override.kind != nil { return type(draws, at: index) }
        if let split = override.split { return self.split(split, pack: draws.packs.kitchen, appearance) }
        let fits = zone.compartments(at: index)
        guard fits.isEmpty else { return fits.map { fit($0, appearance) }.joined(separator: ", ") }
        return draws.cabinet(segments[index])?.name ?? kind(segments[index], appearance)
    }

    static func split(_ split: Split, pack: KitchenSetup?, _ appearance: Appearance) -> String {
        switch split {
        case .drawers(let count): appearance.count("draws.split.drawers", count)
        case .appliance(let device): pack?.appliance[device.rawValue]?.name ?? device.rawValue
        case .door, .pair, .glass, .drawerDoor, .open: appearance.string("draws.split." + split.name)
        }
    }

    static func split(_ draws: DrawsState, at index: Int, _ appearance: Appearance) -> String {
        draws.zone?.override(at: index).split.map { split($0, pack: draws.packs.kitchen, appearance) } ?? appearance.string("draws.split.own")
    }

    static func packRows(kind: CabinetKind, box: Kitchen.Box?) -> [(key: String, path: String)] {
        let wall = box?.wall == true
        var rows: [(key: String, path: String)] = []
        if !wall { rows.append(("draws.pack.plinth", "heights.plinth")) }
        if box?.worktop == true { rows.append(("draws.pack.worktop", "heights.worktop")) }
        if wall { rows.append(("draws.pack.wallGap", "wallGap")) }
        rows += [("draws.pack.width", "kinds." + kind.rawValue + ".width"), ("draws.pack.edge", "front.edge"), ("draws.pack.gap", "front.gap"),
                 ("draws.pack.thickness", "front.thickness"), ("draws.pack.panel", "panel"), ("draws.pack.back", "back")]
        return rows
    }

    static func source(_ value: SetupValue, _ appearance: Appearance) -> String {
        let head = appearance.format("draws.pack.source", appearance.string(value.status.key), appearance.string(value.level.key), value.layer)
        return value.note.isEmpty ? head : head + "\n" + value.note
    }

    static func hinge(_ side: HingeSide, _ appearance: Appearance) -> String {
        appearance.string("draws.hinge." + side.rawValue)
    }

    static func material(_ part: MaterialPart, in variant: Variant, setup: DrawingSetup, _ appearance: Appearance) -> String? {
        guard let option = setup.material(variant.material(part)) else { return nil }
        guard part == .plinth, variant.plinthLikeFront else { return option.name }
        return appearance.format("draws.material.likeFront.named", option.name)
    }

    static func stamp(_ stage: Stage, _ appearance: Appearance) -> String {
        appearance.string(stage.key).uppercased(with: appearance.locale)
    }

    static func lists(_ variant: Variant, _ draws: DrawsState, _ appearance: Appearance) -> [PlanList] {
        let setup = draws.setup
        let inventory = PlanEngine.inventory(variant, packs: draws.packs, library: draws.library())
        let devices = inventory.devices.map { appearance.format("draws.plan.device." + $0.key, String($0.count)) }
        let accessories = [cabinets(inventory.cabinets, appearance)]
            + inventory.accessories.map { appearance.format("draws.plan.accessory." + $0.key, String($0.count)) }
        let materials = MaterialPart.allCases.compactMap { part in
            material(part, in: variant, setup: setup, appearance).map { appearance.format("draws.compare.change", appearance.string(part.key), $0) }
        }
        return [
            PlanList(id: "devices", title: appearance.string("draws.plan.devices"), lines: devices),
            PlanList(id: "accessories", title: appearance.string("draws.plan.accessories"), lines: inventory.cabinets > 0 ? accessories : []),
            PlanList(id: "materials", title: appearance.string("draws.plan.materials"), lines: materials),
        ]
    }

    static func facts(_ draws: DrawsState, _ variant: Variant, scale: Int?, date: Date, _ appearance: Appearance) -> [String: String] {
        let sheet = draws.setup.sheet
        return PlanEngine.facts(project: draws.project, letter: variant.letter, stage: appearance.string(variant.stage.key),
                                scale: PlanEngine.scaleLabel(scale), format: sheet.format, date: PlanEngine.date(date, format: sheet.dateFormat))
    }

    static func cells(_ draws: DrawsState, _ variant: Variant, scale: Int?, date: Date, _ appearance: Appearance) -> [TitleCell] {
        let facts = facts(draws, variant, scale: scale, date: date, appearance)
        return draws.setup.sheet.fields.map { field in
            TitleCell(id: field.id, label: field.label, value: PlanEngine.value(field, facts: facts), wide: field.wide)
        }
    }

    static func mail(_ draws: DrawsState, _ variant: Variant, file: String?, _ appearance: Appearance) -> (subject: String, body: String) {
        let project = draws.project?.title ?? ""
        let subject = appearance.format(project.isEmpty ? "draws.mail.subject.bare" : "draws.mail.subject", variant.letter, project)
        let inventory = PlanEngine.inventory(variant, packs: draws.packs, library: draws.library())
        var lines = [appearance.format("draws.mail.head", variant.letter, appearance.string(variant.stage.key)), ""]
        let drawn = variant.zones.enumerated().filter { !$0.element.parsed.isEmpty }
        if !drawn.isEmpty { lines.append(appearance.string("draws.mail.zones")) }
        for (index, zone) in drawn {
            let name = DrawsText.zone(zone, at: index, appearance)
            lines.append(appearance.count("draws.mail.zone", zone.parsed.count, name, Format.number(zone.total)))
            for (position, segment) in zone.parsed.enumerated() {
                let fits = zone.compartments(at: position).map { fit($0, appearance) }
                let what = zone.override(at: position).split.map { split($0, pack: draws.packs.kitchen, appearance) }
                    ?? (fits.isEmpty ? kind(segment, appearance) : fits.joined(separator: ", "))
                lines.append(appearance.format("draws.mail.line", String(position + 1), Format.number(segment.width), what))
            }
        }
        if inventory.cabinets > 0 { lines.append(appearance.format("draws.mail.cabinets", String(inventory.cabinets))) }
        let materials = MaterialPart.allCases.compactMap { part in
            material(part, in: variant, setup: draws.setup, appearance).map { "- " + appearance.format("draws.compare.change", appearance.string(part.key), $0) }
        }
        if !materials.isEmpty {
            lines += ["", appearance.string("draws.mail.materials")] + materials
        }
        let devices = inventory.devices.map { "- " + appearance.format("draws.plan.device." + $0.key, String($0.count)) }
        if !devices.isEmpty {
            lines += ["", appearance.string("draws.mail.devices")] + devices
        }
        if let file {
            lines += ["", appearance.format("draws.mail.attached", file)]
        }
        return (subject, lines.joined(separator: "\n"))
    }
}
