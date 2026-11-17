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
    static func kind(_ segment: Segment, _ appearance: Appearance) -> String {
        guard segment.kind == .drawers else { return appearance.string(segment.kind.key) }
        return segment.count == 1 ? appearance.string("draws.kind.drawers.one") : appearance.format(segment.kind.key, String(segment.count))
    }

    static func meta(count: Int, total: Int, _ appearance: Appearance) -> String {
        count == 1 ? appearance.format("draws.edition.meta.one", Format.number(total))
            : appearance.format("draws.edition.meta", String(count), Format.number(total))
    }

    static func project(_ draws: DrawsState, _ appearance: Appearance) -> String {
        draws.project?.title ?? appearance.string("draws.project.none")
    }

    static func zone(_ zone: Zone, at index: Int, _ appearance: Appearance) -> String {
        zone.name.isEmpty ? appearance.format("draws.zone.default", String(index + 1)) : zone.name
    }

    static func zoneMeta(_ zone: Zone, _ appearance: Appearance) -> String {
        appearance.format("draws.zone.meta", String(zone.parsed.count), Format.number(zone.total))
    }

    static func fit(_ compartment: Compartment, _ appearance: Appearance) -> String {
        guard compartment.kind.counted else { return appearance.string(compartment.kind.key) }
        let key = compartment.count == 1 ? compartment.kind.key + ".one" : compartment.kind.key + ".many"
        return appearance.format(key, String(compartment.count))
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

    static func faces(_ zone: Zone) -> [SegmentFace] {
        zone.parsed.enumerated().map { face($1, fits: zone.compartments(at: $0)) }
    }

    static func material(_ part: MaterialPart, in edition: Edition, setup: DrawingSetup, _ appearance: Appearance) -> String? {
        guard let option = setup.material(edition.material(part)) else { return nil }
        guard part == .plinth, edition.plinthLikeFront else { return option.name }
        return appearance.format("draws.material.likeFront.named", option.name)
    }

    static func stamp(_ stage: Stage, _ appearance: Appearance) -> String {
        appearance.string(stage.key).uppercased(with: appearance.locale)
    }

    static func lists(_ edition: Edition, setup: DrawingSetup, _ appearance: Appearance) -> [PlanList] {
        let inventory = PlanEngine.inventory(edition)
        let devices = inventory.devices.map { appearance.format("draws.plan.device." + $0.key, String($0.count)) }
        let accessories = [appearance.format("draws.plan.carcasses", String(inventory.carcasses))]
            + inventory.accessories.map { appearance.format("draws.plan.accessory." + $0.key, String($0.count)) }
        let materials = MaterialPart.allCases.compactMap { part in
            material(part, in: edition, setup: setup, appearance).map { appearance.string(part.key) + ": " + $0 }
        }
        return [
            PlanList(id: "devices", title: appearance.string("draws.plan.devices"), lines: devices),
            PlanList(id: "accessories", title: appearance.string("draws.plan.accessories"), lines: inventory.carcasses > 0 ? accessories : []),
            PlanList(id: "materials", title: appearance.string("draws.plan.materials"), lines: materials),
        ]
    }

    static func facts(_ draws: DrawsState, _ edition: Edition, scale: Int?, date: Date, _ appearance: Appearance) -> [String: String] {
        let sheet = draws.setup.sheet
        return PlanEngine.facts(project: draws.project, letter: edition.letter, stage: appearance.string(edition.stage.key),
                                scale: PlanEngine.scaleLabel(scale), format: sheet.format, date: PlanEngine.date(date, format: sheet.dateFormat))
    }

    static func cells(_ draws: DrawsState, _ edition: Edition, scale: Int?, date: Date, _ appearance: Appearance) -> [TitleCell] {
        let facts = facts(draws, edition, scale: scale, date: date, appearance)
        return draws.setup.sheet.fields.map { field in
            TitleCell(id: field.id, label: field.label, value: PlanEngine.value(field, facts: facts), wide: field.wide)
        }
    }

    static func mail(_ draws: DrawsState, _ edition: Edition, file: String?, _ appearance: Appearance) -> (subject: String, body: String) {
        let project = project(draws, appearance)
        let subject = appearance.format("draws.mail.subject", project, edition.letter)
        let inventory = PlanEngine.inventory(edition)
        var lines = [appearance.format("draws.mail.head", edition.letter, appearance.string(edition.stage.key)), ""]
        lines.append(appearance.string("draws.mail.zones"))
        for (index, zone) in edition.zones.enumerated() where !zone.parsed.isEmpty {
            lines.append(appearance.format("draws.mail.zone", DrawsText.zone(zone, at: index, appearance), String(zone.parsed.count),
                                           Format.number(zone.total)))
            for (position, segment) in zone.parsed.enumerated() {
                let fits = zone.compartments(at: position).map { fit($0, appearance) }
                let what = fits.isEmpty ? kind(segment, appearance) : fits.joined(separator: ", ")
                lines.append(appearance.format("draws.mail.line", String(position + 1), Format.number(segment.width), what))
            }
        }
        lines.append(appearance.format("draws.mail.carcasses", String(inventory.carcasses)))
        let materials = MaterialPart.allCases.compactMap { part in
            material(part, in: edition, setup: draws.setup, appearance).map { "- " + appearance.string(part.key) + ": " + $0 }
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
