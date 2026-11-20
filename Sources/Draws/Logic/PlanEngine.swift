import Foundation
import Project

public enum PlanEngine {
    public static let pointsPerMillimetre = 72.0 / 25.4
    static let fileDateFormat = "yyMMdd"
    static let fileDateToken = "jjmmtt"
    static let fileExtension = "pdf"
    static let joiner = "_"
    static let unsafe: Set<Character> = ["/", ":", "\\", "\n", "\r", "\t"]

    public static func facts(project: Project?, letter: String, stage: String, scale: String, format: String, date: String) -> [String: String] {
        var facts: [String: String] = [:]
        for (key, value) in project?.facts.fields ?? [:] { facts[key.lowercased()] = value }
        let number = project?.number ?? ""
        let title = project?.title ?? ""
        let known = [
            "nummer": number, "kunde": project?.customer ?? "", "titel": title, "projekt": number.isEmpty ? title : number,
            "datum": date, "massstab": scale, "format": format, "stufe": stage, "variante": letter,
        ]
        for (key, value) in known where !value.isEmpty { facts[key] = value }
        return facts
    }

    public static func value(_ field: TitleField, facts: [String: String]) -> String {
        field.text.isEmpty ? facts[field.source.lowercased()] ?? "" : field.text
    }

    public static func scaleLabel(_ scale: Int?) -> String {
        scale.map { "1:" + String($0) } ?? ""
    }

    public static func date(_ date: Date, format: String) -> String {
        guard !format.isEmpty else { return "" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = format
        return formatter.string(from: date)
    }

    public static func fileName(_ pattern: String, facts: [String: String], date: Date) -> String {
        var name = ""
        var rest = Substring(pattern)
        while let open = rest.firstIndex(of: "<"), let close = rest[open...].firstIndex(of: ">") {
            name += rest[..<open]
            let token = rest[rest.index(after: open)..<close].lowercased()
            name += token == fileDateToken ? Self.date(date, format: fileDateFormat) : facts[token] ?? ""
            rest = rest[rest.index(after: close)...]
        }
        name += rest
        name = String(name.map { unsafe.contains($0) ? "-" : $0 })
        while name.contains(joiner + joiner) { name = name.replacingOccurrences(of: joiner + joiner, with: joiner) }
        name = name.replacingOccurrences(of: joiner + ".", with: ".")
        while name.hasPrefix(joiner) { name.removeFirst() }
        if (name as NSString).pathExtension.lowercased() != fileExtension { name += "." + fileExtension }
        return name
    }

    public static func changes(from base: Variant, to variant: Variant) -> [Int: ZoneChange] {
        var found: [Int: ZoneChange] = [:]
        for index in 0..<max(base.zones.count, variant.zones.count) {
            let zone = variant.zones.indices.contains(index) ? variant.zones[index] : nil
            let other = base.zones.indices.contains(index) ? base.zones[index] : nil
            let ours = zone?.parsed ?? []
            let theirs = other?.parsed ?? []
            var change = ZoneChange(removed: max(0, theirs.count - ours.count), dropped: zone == nil && !theirs.isEmpty)
            if let zone {
                for (position, segment) in ours.enumerated()
                where !theirs.indices.contains(position) || theirs[position] != segment
                    || zone.compartments(at: position) != (other?.compartments(at: position) ?? [])
                    || zone.override(at: position) != (other?.override(at: position) ?? CabinetOverride()) {
                    change.segments.insert(position)
                }
            }
            if !change.isEmpty { found[index] = change }
        }
        return found
    }

    public static func inventory(_ variant: Variant, packs: DrawingPacks = .empty, library: [LibraryCabinet] = []) -> PlanInventory {
        var inventory = PlanInventory()
        for zone in variant.zones {
            for (index, segment) in zone.parsed.enumerated() {
                let override = zone.override(at: index)
                let own = !segment.code.isEmpty && library.contains { $0.code == segment.code }
                if let pack = packs.kitchen, override.split != nil || override.kind != nil || own {
                    let made = cabinet(segment, fits: zone.compartments(at: index), override: override, library: library, pack: pack)
                    tally(made.fronts ?? Kitchen.make(pack.kinds[made.kind.rawValue]?.front ?? "").map { [$0] } ?? [], into: &inventory)
                    continue
                }
                switch segment.kind {
                case .sink: inventory.sinks += 1
                case .dishwasher: inventory.dishwashers += 1
                case .plain, .door, .drawers: break
                }
                if segment.kind != .dishwasher { inventory.cabinets += 1 }
                let fits = zone.compartments(at: index)
                if fits.isEmpty, segment.kind == .drawers { inventory.drawers += segment.count }
                for fit in fits {
                    switch fit.kind {
                    case .drawer: inventory.drawers += fit.count
                    case .open: inventory.open += 1
                    case .shelves: inventory.shelves += fit.count
                    case .appliance: inventory.appliances += 1
                    }
                }
            }
        }
        return inventory
    }

    static func tally(_ fronts: [Front], into inventory: inout PlanInventory) {
        if fronts.count != 1 || fronts[0].appliance != .dishwasher { inventory.cabinets += 1 }
        for front in fronts {
            switch front.type {
            case .drawers: inventory.drawers += front.drawers?.count ?? front.count ?? 1
            case .open: inventory.open += 1
            case .door, .glass: break
            case .appliance:
                switch front.appliance {
                case .sink: inventory.sinks += 1
                case .dishwasher: inventory.dishwashers += 1
                default: inventory.appliances += 1
                }
            }
        }
    }
}
